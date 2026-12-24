export type DataRecord = Record<string, any>;

export type Tone = 'teal' | 'blue' | 'neutral' | 'alert';

export interface ChangeRow {
  bucket: string;
  id: string;
  data: DataRecord | null;
}

export interface StoreSnapshot {
  revision: number;
  buckets: Record<string, Record<string, DataRecord>>;
  seed: DataRecord;
  sheetsSeed: DataRecord[];
}

export interface TaxonomyNode {
  id: string;
  name: string;
  kind: 'domain' | 'pattern' | 'subpattern';
  parent_id: string | null;
  track?: string;
  tier?: number;
  definition?: string;
  summary?: string;
  explain_md?: string;
  when_not_to_use?: string;
  brute_force?: string;
  optimization?: string;
  signals?: string[];
  traps?: string[];
  prerequisites?: string[];
  canonical?: Array<{
    title: string;
    source: string;
    source_id?: string;
    url?: string;
    verified?: boolean;
  }>;
}

export interface ProblemSection {
  kind: 'question' | 'constraints' | 'example';
  title: string;
  body: string;
}

export type AppRoute =
  | { name: 'today' }
  | { name: 'library' }
  | { name: 'node'; id: string }
  | { name: 'studio'; id: string }
  | { name: 'problem'; id: string }
  | { name: 'sheets' }
  | { name: 'sheet'; id: string }
  | { name: 'zen'; sheetId: string }
  | { name: 'log'; problemId?: string }
  | { name: 'settings' }
  | { name: 'analytics' }
  | { name: 'reports' }
  | { name: 'report'; id: string }
  | { name: 'history' }
  | { name: 'due' }
  | { name: 'revision' };
