import {readFile} from 'node:fs/promises';
import type {Node} from './generation.ts';
import type {Metadata, SourceState} from './sources.ts';

interface CatalogueNode extends Node {
  slug: string;
  signals?: string[];
  canonical?: {verified: boolean; source: string; source_id: string}[];
  traps?: string[];
  canonical_gap?: string;
}
interface Mapping {source: string; label: string; nodes: string[]}
interface EditorialGap {source: string; label: string; status: string; owner: string; note?: string}
interface Seed {
  nodes: CatalogueNode[];
  leetcode_reference_tags: string[];
  recognition: {mappings: Mapping[]; unmapped: EditorialGap[]};
  cses: string[];
  neetcode: string[];
}
export interface Decision {
  source: string;
  label: string;
  status: 'mapped' | 'ignored';
  node_id?: string;
  reason?: string;
}
interface SourceReport {
  id: string;
  status: string;
  fetched_at: string | null;
  attempted_at: string | null;
  error: string | null;
  problems: number | null;
  tags: number | null;
  mapped: number | null;
  ignored: number | null;
  unmapped: number | null;
}
interface InboxItem {
  source: string;
  label: string;
  owner: string;
  status: string;
  note?: string;
  observed: boolean;
  examples: Metadata[];
}

export async function coverageSeed(): Promise<Seed> {
  const [catalogue, sourceLists, bundled] = await Promise.all([
    readFile(new URL('../../mobile/assets/taxonomy.json', import.meta.url), 'utf8'),
    readFile(new URL('../../../docs/research/source_lists.json', import.meta.url), 'utf8'),
    readFile(new URL('../../mobile/assets/sheets.json', import.meta.url), 'utf8'),
  ]);
  const sheets = JSON.parse(bundled) as {id: string; items: {section: string}[]}[];
  const neetcode = (sheets.find(s => s.id === 'neetcode150')?.items ?? [])
    .map(i => i.section.replaceAll(' & ', ' and ').replace(/([12]-D) Dynamic Programming$/, '$1 DP'));
  return {...JSON.parse(catalogue), cses: Object.keys(JSON.parse(sourceLists).CSES),
    neetcode: [...new Set(neetcode)]};
}

export function audit(seed: Seed, states: Record<'codeforces' | 'atcoder', SourceState>,
  resolutions: Decision[] = [], now = new Date()) {
  const inbox = new Map<string, InboxItem>();
  const nodes = new Set(seed.nodes.map(node => node.id));
  const key = (source: string, label: string) => `${source}:${label.trim().toLowerCase()}`;
  const mapped = new Set(seed.recognition.mappings.filter(m =>
    m.nodes.length > 0 && m.nodes.every(id => nodes.has(id))).map(m => key(m.source, m.label)));
  const decisions = new Map(resolutions.map(r => [key(r.source, r.label), r]));
  for (const item of seed.recognition.unmapped) {
    const decision = decisions.get(key(item.source, item.label));
    if ((decision?.status === 'mapped' && nodes.has(decision.node_id ?? '')) ||
        (decision?.status === 'ignored' && decision.reason?.trim())) continue;
    inbox.set(key(item.source, item.label), {...item, observed: false, examples: []});
  }
  function count(id: string, input: string[] | null, report: Partial<SourceReport> = {}): SourceReport {
    const source = {id, status: 'static', fetched_at: null, attempted_at: null,
      error: null, problems: null, tags: null, mapped: null, ignored: null, unmapped: null, ...report};
    if (!input) return source;
    const labels = [...new Set(input)].sort();
    let found = 0, ignored = 0;
    for (const label of labels) {
      const idAndTag = key(id, label);
      const decision = decisions.get(idAndTag);
      if (mapped.has(idAndTag) || (decision?.status === 'mapped' && nodes.has(decision.node_id ?? ''))) {
        found++;
      } else if (decision?.status === 'ignored' && decision.reason?.trim()) {
        ignored++;
      } else {
        inbox.set(idAndTag, {
          ...inbox.get(idAndTag), source: id, label, owner: 'Catalogue maintainer', status: 'open', observed: true,
          examples: id === 'codeforces' ? states.codeforces.problems
            .filter(p => p.tags.includes(label)).slice(0, 5) : [],
        });
      }
    }
    return {...source, tags: labels.length, mapped: found, ignored, unmapped: labels.length - found - ignored};
  }
  const cf = states.codeforces;
  const at = states.atcoder;
  const info = (s: SourceState) => ({
    status: s.status, fetched_at: s.fetched_at, attempted_at: s.attempted_at,
    error: s.error, problems: s.fetched_at ? s.problems.length : null,
  });
  const sources = [
    count('leetcode', seed.leetcode_reference_tags),
    count('codeforces', cf.fetched_at ? cf.problems.flatMap(p => p.tags) : null, info(cf)),
    count('atcoder', null, info(at)),
    count('cses', seed.cses),
    count('neetcode', seed.neetcode.length ? seed.neetcode : null,
      {status: seed.neetcode.length ? 'static' : 'unavailable'}),
    ...['cp_algorithms', 'striver', 'interview'].map(id =>
      count(id, null, {status: 'unavailable', error: 'Independent coverage inventory is unavailable.'})),
  ];
  const subpatterns = seed.nodes.filter(n => n.kind === 'subpattern');
  return {
    version: 1,
    audited_at: now.toISOString(),
    sources,
    catalogue: {
      subpatterns: subpatterns.length,
      missing_fields: subpatterns.filter(n => !n.definition?.trim() || !n.name.trim() ||
        !n.signals?.length || !n.parent_id || !nodes.has(n.parent_id)).map(n => n.id),
      missing_examples: subpatterns.filter(n => new Set((n.canonical ?? [])
        .filter(p => p.verified).map(p => `${p.source}:${p.source_id}`)).size < 3)
        .map(n => ({node_id: n.id, reason: n.canonical_gap || null})),
      missing_traps: subpatterns.filter(n => !n.traps?.some(t => t.trim())).map(n => n.id),
    },
    inbox: [...inbox.values()],
  };
}

export type CoverageReport = ReturnType<typeof audit>;
