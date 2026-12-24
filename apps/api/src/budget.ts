import {DatabaseSync} from 'node:sqlite';
import {GenerationError, validateBatch} from './generation.ts';
import type {Problem} from './generation.ts';

interface Limits {
  dailyGenerations: number;
  dailySpend: number;
  callReserve: number;
}

interface RequestRow {
  node: string;
  state: string;
  payload: string | null;
  updated: number;
  tries: number;
}

export function openBudget(file: string, limits: Limits) {
  const db = new DatabaseSync(file);
  db.exec('PRAGMA busy_timeout = 5000; BEGIN IMMEDIATE;');
  try {
    const version = db.prepare('PRAGMA user_version').get()?.user_version;
    if (version === 0) {
      db.exec(`
        CREATE TABLE requests (
          id TEXT PRIMARY KEY, node TEXT NOT NULL,
          state TEXT NOT NULL CHECK (state IN ('running','failed','done')),
          payload TEXT, updated INTEGER NOT NULL, tries INTEGER NOT NULL
        );
        CREATE INDEX requests_running ON requests(state, updated);
        CREATE TABLE daily_budget (
          day TEXT PRIMARY KEY, generations INTEGER NOT NULL DEFAULT 0,
          reserved_micro_usd INTEGER NOT NULL DEFAULT 0
        );
        PRAGMA user_version = 1;
      `);
    } else if (version !== 1) {
      throw new Error('Unsupported proxy database schema.');
    }
    db.exec('COMMIT');
  } catch (error) {
    db.exec('ROLLBACK');
    db.close();
    throw error;
  }
  const read = db.prepare('SELECT node, state, payload, updated, tries FROM requests WHERE id = ?');
  const initDay = db.prepare('INSERT OR IGNORE INTO daily_budget(day) VALUES (?)');
  const countGeneration = db.prepare(`
    UPDATE daily_budget SET generations = generations + 1
    WHERE day = ? AND generations < ?
  `);
  const reserveCost = db.prepare(`
    UPDATE daily_budget SET reserved_micro_usd = reserved_micro_usd + ?
    WHERE day = ? AND reserved_micro_usd <= ?
  `);
  const current = db.prepare("SELECT id FROM requests WHERE state = 'running' AND updated >= ? LIMIT 1");
  const start = db.prepare(`
    INSERT INTO requests(id,node,state,updated,tries) VALUES (?,?,'running',?,1)
    ON CONFLICT(id) DO UPDATE SET state='running', updated=excluded.updated, tries=tries+1
  `);
  const finish = db.prepare('UPDATE requests SET state=?, payload=?, updated=? WHERE id=? AND updated=?');

  function transaction<T>(callback: () => T): T {
    db.exec('BEGIN IMMEDIATE');
    try {
      const result = callback();
      db.exec('COMMIT');
      return result;
    } catch (error) {
      db.exec('ROLLBACK');
      throw error;
    }
  }

  return {
    start(id: string, node: string, now = new Date()): {cached: Problem[] | null; started: number} {
      return transaction(() => {
        const started = now.getTime();
        const previous = read.get(id) as RequestRow | undefined;
        if (previous?.node !== undefined && previous.node !== node) {
          throw new GenerationError(409, 'Request ID already belongs to a different sub-pattern.');
        }
        if (previous?.state === 'done') {
          return {cached: validateBatch({problems: JSON.parse(previous.payload!)}), started};
        }
        if (current.get(started - 90_000)) {
          throw new GenerationError(429, 'A generation request is already in progress.');
        }
        if (previous && previous.tries >= 2) {
          throw new GenerationError(409, 'Retry limit reached for this practice set.');
        }
        const day = now.toISOString().slice(0, 10);
        initDay.run(day);
        if (!countGeneration.run(day, limits.dailyGenerations).changes) {
          throw new GenerationError(429, 'Daily generation limit reached.');
        }
        start.run(id, node, started);
        return {cached: null, started};
      });
    },
    beforeProviderCall(now = new Date()) {
      transaction(() => {
        const day = now.toISOString().slice(0, 10);
        initDay.run(day);
        if (!reserveCost.run(limits.callReserve, day, limits.dailySpend - limits.callReserve).changes) {
          throw new GenerationError(429, 'Daily spending allowance reached.');
        }
      });
    },
    finish(id: string, started: number, problems: Problem[] | null) {
      finish.run(problems ? 'done' : 'failed', problems ? JSON.stringify(problems) : null,
        Date.now(), id, started);
    },
    close: () => db.close(),
  };
}
