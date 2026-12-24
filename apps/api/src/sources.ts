import {DatabaseSync} from 'node:sqlite';

export const sourceNames = ['codeforces', 'atcoder'] as const;
export type Source = typeof sourceNames[number];
export type SourceStatus = 'disabled' | 'unavailable' | 'fresh' | 'stale';
export const refreshPeriod = 86_400_000;
const requestTimeout = 15_000;
const maxBytes = 24 * 1024 * 1024;

const urls = {
  codeforces: 'https://codeforces.com/api/problemset.problems',
  atcoder: 'https://kenkoooo.com/atcoder/resources/problems.json',
};

export interface Metadata {
  source: Source;
  source_id: string;
  title: string;
  url: string;
  rating?: number;
  tags: string[];
}

export interface SourceState {
  status: SourceStatus;
  fetched_at: string | null;
  attempted_at: string | null;
  error: string | null;
  problems: Metadata[];
}

function record(value: unknown): Record<string, unknown> {
  if (!value || typeof value !== 'object' || Array.isArray(value)) {
    throw new Error('Metadata response has an invalid object.');
  }
  return value as Record<string, unknown>;
}

export function parseMetadata(source: Source, input: unknown): Metadata[] {
  let rows = input;
  if (source === 'codeforces') {
    const response = record(input);
    if (response.status !== 'OK') throw new Error('Codeforces declined the request.');
    rows = record(response.result).problems;
  }
  if (!Array.isArray(rows) || !rows.length) throw new Error('Metadata response has no problems.');
  const problems = new Map<string, Metadata>();
  for (const row of rows) {
    const {id, contest_id, title, contestId, index, name, rating, tags} = record(row);
    const label = source === 'codeforces' ? name : title;
    if (typeof label !== 'string' || !label.trim() || label.length > 500) {
      throw new Error('Metadata response has an invalid title.');
    }
    let problem: Metadata;
    if (source === 'codeforces') {
      if (typeof contestId !== 'number' || !Number.isSafeInteger(contestId) || contestId < 1 ||
          typeof index !== 'string' || !/^[A-Za-z0-9]{1,12}$/.test(index) ||
          !Array.isArray(tags) || !tags.every((tag: unknown) => typeof tag === 'string' && tag.trim() &&
            tag.length < 100)) throw new Error('Codeforces metadata is incomplete.');
      problem = {
        source, source_id: `${contestId}${index}`, title: label.trim(),
        url: `https://codeforces.com/problemset/problem/${contestId}/${index}`,
        ...(typeof rating === 'number' && Number.isSafeInteger(rating) && rating > 0 ? {rating} : {}),
        tags: [...new Set<string>(tags.map((tag: string) => tag.trim().toLowerCase()))].sort(),
      };
    } else {
      if (typeof id !== 'string' || typeof contest_id !== 'string' ||
          !/^[\w-]{1,100}$/.test(id) || !/^[\w-]{1,100}$/.test(contest_id)) {
        throw new Error('AtCoder metadata is incomplete.');
      }
      problem = {source, source_id: id, title: label.trim(), tags: [],
        url: `https://atcoder.jp/contests/${contest_id}/tasks/${id}`};
    }
    if (problems.has(problem.source_id)) throw new Error('Metadata response contains duplicate problem IDs.');
    problems.set(problem.source_id, problem);
  }
  return [...problems.values()].sort((a, b) => a.source_id.localeCompare(b.source_id, 'en'));
}

async function boundedJson(reply: Response): Promise<unknown> {
  if (!reply.ok || !reply.body) {
    await reply.body?.cancel();
    throw new Error(`Source returned HTTP ${reply.status}.`);
  }
  const reader = reply.body.getReader();
  const decoder = new TextDecoder('utf-8', {fatal: true});
  let total = 0;
  const parts: string[] = [];
  try {
    while (true) {
      const chunk = await reader.read();
      if (chunk.done) break;
      total += chunk.value.byteLength;
      if (total > maxBytes) throw new Error('Source response exceeded the size limit.');
      parts.push(decoder.decode(chunk.value, {stream: true}));
    }
    parts.push(decoder.decode());
    return JSON.parse(parts.join(''));
  } finally {
    await reader.cancel().catch(() => {});
  }
}

interface CacheRow {
  fetched: number | null;
  attempted: number | null;
  next_attempt: number;
  failures: number;
  payload: string | null;
  error: string | null;
}

export function openSources(file: string, options: {
  enabled: readonly Source[];
  request?: typeof fetch;
  clock?: () => number;
}) {
  const db = new DatabaseSync(file);
  db.exec('PRAGMA busy_timeout = 5000; BEGIN IMMEDIATE;');
  try {
    const version = db.prepare('PRAGMA user_version').get()?.user_version;
    if (version === 0) {
      db.exec(`CREATE TABLE snapshots (
        source TEXT PRIMARY KEY, fetched INTEGER, attempted INTEGER,
        next_attempt INTEGER NOT NULL DEFAULT 0, failures INTEGER NOT NULL DEFAULT 0,
        payload TEXT, error TEXT
      ); PRAGMA user_version = 1;`);
    } else if (version !== 1) {
      throw new Error('Unsupported source snapshot schema.');
    }
    db.exec('COMMIT');
  } catch (error) {
    db.exec('ROLLBACK');
    db.close();
    throw error;
  }
  const enabled = new Set(options.enabled);
  const now = options.clock ?? Date.now;
  const request = options.request ?? fetch;
  const insert = db.prepare('INSERT OR IGNORE INTO snapshots(source) VALUES (?)');
  const read = db.prepare('SELECT * FROM snapshots WHERE source=?');
  const reserve = db.prepare(`UPDATE snapshots SET attempted=?, next_attempt=?
    WHERE source=? AND next_attempt<=?`);
  const finished = db.prepare(`UPDATE snapshots
    SET fetched=?, payload=?, error=NULL, failures=0, next_attempt=?
    WHERE source=? AND attempted=?`);
  const failed = db.prepare(`UPDATE snapshots SET error=?, failures=?, next_attempt=?
    WHERE source=? AND attempted=?`);
  for (const source of sourceNames) insert.run(source);
  const snapshots = new Map<Source, {payload: string; problems: Metadata[]}>();
  const flights = new Map<Source, Promise<void>>();
  let closing = false;

  function state(source: Source): SourceState {
    const row = read.get(source) as unknown as CacheRow;
    let cache = snapshots.get(source);
    if (row.payload && row.payload !== cache?.payload) {
      cache = {payload: row.payload, problems: JSON.parse(row.payload) as Metadata[]};
      snapshots.set(source, cache);
    }
    const status = !enabled.has(source) ? 'disabled'
      : !cache || row.fetched === null ? 'unavailable'
      : row.error || now() - row.fetched >= refreshPeriod ? 'stale' : 'fresh';
    return {
      status, fetched_at: row.fetched === null ? null : new Date(row.fetched).toISOString(),
      attempted_at: row.attempted === null ? null : new Date(row.attempted).toISOString(),
      error: row.error, problems: cache?.problems ?? [],
    };
  }

  async function refresh(source: Source) {
    const start = now();
    if (!reserve.run(start, start + requestTimeout + 2000, source, start).changes) return;
    try {
      const reply = await request(urls[source], {
        headers: {accept: 'application/json', 'user-agent': 'Pattern-Studio/1.0 (public problem metadata)'},
        redirect: 'error', signal: AbortSignal.timeout(requestTimeout),
      });
      const problems = parseMetadata(source, await boundedJson(reply));
      const success = now();
      finished.run(success, JSON.stringify(problems), success + refreshPeriod, source, start);
    } catch (error) {
      const attempts = (read.get(source) as unknown as CacheRow).failures + 1;
      const delay = Math.min(60 * 60_000, 2000 * 2 ** Math.min(11, attempts - 1));
      const explanation = error instanceof Error && /^(?:Metadata|Source|Codeforces|AtCoder) /.test(error.message)
        ? error.message : 'Could not read the source response.';
      failed.run(explanation, attempts, Math.max(now(), start + delay), source, start);
    }
  }

  return {
    states: () => ({codeforces: state('codeforces'), atcoder: state('atcoder')}),
    refresh(selected: readonly Source[] = sourceNames): Promise<void> {
      if (closing) return Promise.resolve();
      return Promise.all([...new Set(selected)].filter(source => enabled.has(source)).map(source => {
        const existing = flights.get(source);
        if (existing) return existing;
        const pending = refresh(source).finally(() => { flights.delete(source); });
        flights.set(source, pending);
        return pending;
      })).then(() => {});
    },
    async close() {
      closing = true;
      await Promise.allSettled(flights.values());
      db.close();
    },
  };
}
