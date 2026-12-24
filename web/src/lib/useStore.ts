import { useCallback, useEffect, useMemo, useState } from 'react';
import { commitChanges, generatePatternBatch, loadSnapshot } from '../api/storage';
import { formatGeneratedStatement, isSolvedResult, localDay, newId } from '../lib/roadmap';
import type { ChangeRow, DataRecord, StoreSnapshot, TaxonomyNode } from '../lib/types';

export interface PracticeStore {
  snapshot: StoreSnapshot;
  nodes: TaxonomyNode[];
  nodeById: Map<string, TaxonomyNode>;
  subpatterns: TaxonomyNode[];
  problems: Record<string, DataRecord>;
  attempts: DataRecord[];
  sheets: DataRecord[];
  sheetItems: DataRecord[];
  reports: DataRecord[];
  preferences: DataRecord;
  revisions: DataRecord[];
  historyForProblem: (problemId: string) => DataRecord[];
  statusForNode: (nodeId: string) => string;
  isProblemSolved: (problemId: string) => boolean;
  commit: (changes: ChangeRow[]) => Promise<void>;
  refresh: () => Promise<void>;
  setPreference: (key: string, value: unknown) => Promise<void>;
  toggleStar: (problemId: string) => Promise<void>;
  saveAttempt: (input: {
    problemId?: string;
    title: string;
    statement?: string;
    subpatternId?: string;
    result: string;
    language?: string;
    confidence?: number;
    code?: string;
    notes?: string;
    rawPaste?: string;
  }) => Promise<string>;
  generateBatch: (nodeId: string) => Promise<string>;
}

const DEFAULT_PREFS: DataRecord = {
  language: '',
  hide_pattern_names: true,
  starred_problems: [],
  codeforces: false,
  atcoder: false,
  refresh_minutes: 60,
};

// Keep bundled problem identities compatible with Android's sheet importer.
function problemKeys(item: DataRecord): string[] {
  const keys: string[] = [];
  const source = String(item.source ?? '').trim().toLowerCase();
  const platform = source === 'lc' ? 'leetcode' : source === 'cf' ? 'codeforces' : source;
  let id = String(item.source_id ?? '').trim().toLowerCase();
  const prefixes = [platform, ...(platform === 'leetcode' ? ['lc'] : platform === 'codeforces' ? ['cf'] : [])];
  for (const prefix of prefixes) {
    if (!id.startsWith(prefix + ':')) continue;
    id = id.slice(prefix.length + 1).trim();
    break;
  }
  if (['leetcode', 'cses'].includes(platform) && /^\d+$/.test(id)) id = id.replace(/^0+(?=\d)/, '');
  if (platform && id) keys.push(`source:${platform}:${id}`);
  try {
    const url = new URL(String(item.url ?? ''));
    if (url.protocol !== 'https:' || url.username || url.password) return keys;
    const host = url.hostname.replace(/^www\./, '');
    const path = url.pathname.replace(/\/+$/, '');
    const task = ['cses.fi', 'new.cses.fi'].includes(host) && /^\/problemset\/task\/(\d+)$/.exec(path);
    if (task) keys.push(`source:cses:${task[1]}`);
    keys.push(`url:${host}${url.port ? ':' + url.port : ''}${path}`);
  } catch {
    // A source ID can identify a problem without a URL.
  }
  return keys;
}

export function usePracticeStore(token: string) {
  const [snapshot, setSnapshot] = useState<StoreSnapshot | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  const refresh = useCallback(async () => {
    setLoading(true);
    setError(null);
    try {
      const data = await loadSnapshot(token);
      setSnapshot(data);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Could not load backend data.');
    } finally {
      setLoading(false);
    }
  }, [token]);

  useEffect(() => {
    void refresh();
  }, [refresh]);

  const commit = useCallback(
    async (changes: ChangeRow[]) => {
      if (!snapshot) throw new Error('Load data before saving.');
      const nextRev = await commitChanges(token, snapshot.revision, changes);
      setSnapshot((prev) => {
        if (!prev) return prev;
        const buckets = { ...prev.buckets };
        for (const ch of changes) {
          const bucket = { ...(buckets[ch.bucket] ?? {}) };
          if (ch.data === null) delete bucket[ch.id];
          else bucket[ch.id] = ch.data;
          buckets[ch.bucket] = bucket;
        }
        return { ...prev, revision: nextRev, buckets };
      });
    },
    [snapshot, token],
  );

  const store = useMemo<PracticeStore | null>(() => {
    if (!snapshot) return null;
    const taxBucket = snapshot.buckets.taxonomy ?? {};
    const nodes = Object.values(taxBucket) as TaxonomyNode[];
    const nodeById = new Map(nodes.map((n) => [n.id, n]));
    const subpatterns = nodes.filter((n) => n.kind === 'subpattern');
    const problems = { ...snapshot.buckets.problems };
    const attempts = Object.values(snapshot.buckets.attempts ?? {}).sort((a, b) =>
      String(b.created_at ?? '').localeCompare(String(a.created_at ?? '')),
    );
    const reports = Object.values(snapshot.buckets.weekly_reports ?? {}).sort((a, b) =>
      String(b.id ?? '').localeCompare(String(a.id ?? '')),
    );
    const revisions = Object.values(snapshot.buckets.revisions ?? {}).sort((a, b) =>
      String(b.scheduled_day ?? '').localeCompare(String(a.scheduled_day ?? '')),
    );

    // Combine seeded sheets with any user-saved sheets.
    const remoteSheets = snapshot.buckets.sheets ?? {};
    const remoteSheetItems = snapshot.buckets.sheet_items ?? {};
    const sheetsMap: Record<string, DataRecord> = {};
    const itemsMap: Record<string, DataRecord> = { ...remoteSheetItems };
    const populatedSheets = new Set(Object.values(remoteSheetItems).map(item => item.sheet_id));
    const externalProblems = new Map<string, string>();
    for (const [id, problem] of Object.entries(problems)) {
      if (id.startsWith('external:')) for (const key of problemKeys(problem)) externalProblems.set(key, id);
    }
    for (const sheet of snapshot.sheetsSeed) {
      const { items, ...metadata } = sheet;
      sheetsMap[sheet.id] = remoteSheets[sheet.id] ?? metadata;
      if (populatedSheets.has(sheet.id)) continue;
      for (const item of items as DataRecord[]) {
        const keys = problemKeys(item);
        const existingId = keys.map(key => externalProblems.get(key)).find(Boolean);
        const problemId = existingId ?? (keys.length
          ? `external:${keys[0]}`
          : JSON.stringify(['sheet', sheet.id, String(item.title).toLowerCase()]));
        problems[problemId] ??= { ...item, id: problemId, catalogue_only: true };
        for (const key of keys) externalProblems.set(key, problemId);
        const id = JSON.stringify([sheet.id, problemId]);
        itemsMap[id] ??= {
          id, sheet_id: sheet.id, problem_id: problemId,
          section: item.section, subsection: item.subsection,
          order: item.order, pattern_ids: item.pattern_ids ?? [],
        };
      }
    }
    Object.assign(sheetsMap, remoteSheets);

    const prefsRaw = snapshot.buckets.preferences?.settings ?? {};
    const preferences: DataRecord = { ...DEFAULT_PREFS, ...prefsRaw };

    const attemptsByProblem = new Map<string, DataRecord[]>();
    const attemptsByNode = new Map<string, DataRecord[]>();
    for (const a of attempts) {
      if (a.problem_id) {
        const list = attemptsByProblem.get(a.problem_id) ?? [];
        list.push(a);
        attemptsByProblem.set(a.problem_id, list);
      }
      if (a.subpattern_id) {
        const list = attemptsByNode.get(a.subpattern_id) ?? [];
        list.push(a);
        attemptsByNode.set(a.subpattern_id, list);
      }
    }

    const isProblemSolved = (problemId: string) =>
      (attemptsByProblem.get(problemId) ?? []).some((a) => isSolvedResult(a.result));

    const statusForNode = (nodeId: string) => {
      const list = attemptsByNode.get(nodeId) ?? [];
      if (list.length === 0) return 'Not started';
      if (list.some((a) => isSolvedResult(a.result))) return 'Practiced';
      return 'In progress';
    };

    const setPreference = async (key: string, value: unknown) => {
      const next = { ...preferences, [key]: value };
      await commit([{ bucket: 'preferences', id: 'settings', data: next }]);
    };

    const toggleStar = async (problemId: string) => {
      const current = new Set<string>(
        Array.isArray(preferences.starred_problems) ? preferences.starred_problems : [],
      );
      if (current.has(problemId)) current.delete(problemId);
      else current.add(problemId);
      await setPreference('starred_problems', [...current]);
    };

    const saveAttempt: PracticeStore['saveAttempt'] = async (input) => {
      const now = new Date().toISOString();
      const problemId = input.problemId ?? newId();
      const attemptId = newId();
      const changes: ChangeRow[] = [];

      if (!snapshot.buckets.problems?.[problemId]) {
        changes.push({
          bucket: 'problems',
          id: problemId,
          data: {
            ...(problems[problemId] ?? {}),
            id: problemId,
            title: input.title.trim() || problems[problemId]?.title || 'Practice problem',
            statement: input.statement ?? problems[problemId]?.statement ?? '',
            source: problems[problemId]?.source ?? 'pasted',
            target_subpattern_id: input.subpatternId ?? null,
            created_at: now,
          },
        });
      }

      changes.push({
        bucket: 'attempts',
        id: attemptId,
        data: {
          id: attemptId,
          problem_id: problemId,
          subpattern_id: input.subpatternId ?? problems[problemId]?.target_subpattern_id ?? null,
          result: input.result,
          language: input.language || preferences.language || null,
          confidence: input.confidence ?? null,
          code: input.code ?? '',
          notes: input.notes ?? '',
          raw_paste: input.rawPaste ?? '',
          local_day: localDay(),
          created_at: now,
        },
      });

      await commit(changes);
      return attemptId;
    };

    const generateBatch = async (nodeId: string) => {
      const items = await generatePatternBatch(token, nodeId);
      const batchId = newId();
      const now = new Date().toISOString();
      const changes: ChangeRow[] = [
        {
          bucket: 'practice_batches',
          id: batchId,
          data: { id: batchId, subpattern_id: nodeId, created_at: now },
        },
      ];
      items.forEach((item, idx) => {
        const pid = newId();
        changes.push({
          bucket: 'problems',
          id: pid,
          data: {
            id: pid,
            batch_id: batchId,
            slot_index: idx + 1,
            title: item.title,
            statement: formatGeneratedStatement(item),
            source: 'generated',
            target_subpattern_id: nodeId,
            created_at: now,
          },
        });
      });
      await commit(changes);
      return batchId;
    };

    return {
      snapshot,
      nodes,
      nodeById,
      subpatterns,
      problems,
      attempts,
      sheets: Object.values(sheetsMap),
      sheetItems: Object.values(itemsMap),
      reports,
      preferences,
      revisions,
      historyForProblem: (id) => attemptsByProblem.get(id) ?? [],
      statusForNode,
      isProblemSolved,
      commit,
      refresh,
      setPreference,
      toggleStar,
      saveAttempt,
      generateBatch,
    };
  }, [snapshot, commit, refresh, token]);

  return { store, loading, error, refresh };
}
