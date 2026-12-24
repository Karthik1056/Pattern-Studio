import type { ChangeRow, DataRecord, StoreSnapshot } from '../lib/types';

// Dev uses Vite proxy (/api -> https://cache-money-api.vercel.app).
// Production uses VITE_API_URL or same-origin /api rewrite (vercel.json).
const API_BASE = (import.meta.env.VITE_API_URL as string | undefined)?.replace(/\/$/, '') ?? '';
const API = `${API_BASE}/api/pattern-studio`;

async function fetchJson<T>(url: string, init?: RequestInit, token?: string): Promise<T> {
  const response = await fetch(url, {
    ...init,
    headers: {
      ...(init?.body ? { 'content-type': 'application/json' } : {}),
      ...(token ? { authorization: `Bearer ${token}` } : {}),
      ...init?.headers,
    },
  });
  if (!response.ok) {
    let message = `Request failed (${response.status})`;
    try {
      const payload = await response.json();
      if (payload?.error) message = String(payload.error);
    } catch {
      // ignore non-JSON body
    }
    throw new Error(message);
  }
  return response.status === 204 ? undefined as T : (await response.json()) as T;
}

export function googleSignInConfig() {
  return fetchJson<{ googleClientId: string | null }>(`${API}/auth/config`);
}

export function signIn(method: 'signup' | 'login' | 'google', payload: Record<string, string>) {
  return fetchJson<{ token: string }>(`${API}/auth/${method}`, {
    method: 'POST',
    body: JSON.stringify(payload),
  });
}

export function signOut(token: string) {
  return fetchJson<void>(`${API}/auth/logout`, { method: 'POST' }, token);
}

export async function loadSnapshot(token: string): Promise<StoreSnapshot> {
  const [seed, sheetsSeed, remote] = await Promise.all([
    fetchJson<DataRecord>('/data/taxonomy.json'),
    fetchJson<DataRecord[]>('/data/sheets.json'),
    fetchRemoteRecords(token),
  ]);

  const buckets: Record<string, Record<string, DataRecord>> = {};
  for (const row of remote.items) {
    if (!row?.bucket || !row?.id || !row?.data) continue;
    if (!buckets[row.bucket]) buckets[row.bucket] = {};
    buckets[row.bucket][row.id] = row.data;
  }

  // Merge taxonomy seed nodes when not already overridden remotely.
  if (!buckets.taxonomy) buckets.taxonomy = {};
  for (const node of (seed.nodes ?? []) as DataRecord[]) {
    if (!buckets.taxonomy[node.id]) buckets.taxonomy[node.id] = node;
  }

  return { revision: remote.revision, buckets, seed, sheetsSeed };
}

async function fetchRemoteRecords(token: string): Promise<{
  revision: number;
  items: Array<{ bucket: string; id: string; data: DataRecord }>;
}> {
  const items: Array<{ bucket: string; id: string; data: DataRecord }> = [];
  let offset: number | null = 0;
  let revision: number | null = null;
  while (offset !== null) {
    const page: {
      revision: number;
      next_offset: number | null;
      items: Array<{ bucket: string; id: string; data: DataRecord }>;
    } = await fetchJson(
      `${API_BASE}/api/pattern-studio/records?offset=${offset}&limit=3000`,
      undefined,
      token,
    );
    if (revision !== null && revision !== page.revision) {
      throw new Error('Data changed while loading. Retry.');
    }
    revision = page.revision;
    items.push(...(page.items ?? []));
    offset = page.next_offset ?? null;
  }
  return { revision: revision ?? 0, items };
}

export async function commitChanges(
  token: string,
  revision: number,
  changes: ChangeRow[],
): Promise<number> {
  const res = await fetchJson<{ revision: number }>(
    `${API_BASE}/api/pattern-studio/records/commit`,
    {
      method: 'POST',
      body: JSON.stringify({ revision, changes }),
    },
    token,
  );
  return res.revision;
}

export async function generatePatternBatch(token: string, patternId: string): Promise<DataRecord[]> {
  const payload = await fetchJson<{ items?: DataRecord[] }>(
    `${API_BASE}/api/pattern-studio/generate`,
    {
      method: 'POST',
      body: JSON.stringify({ pattern_id: patternId, difficulty: 'Mixed' }),
    },
    token,
  );
  if (!Array.isArray(payload.items) || payload.items.length !== 10) {
    throw new Error('The backend must return exactly ten problems.');
  }
  return payload.items;
}
