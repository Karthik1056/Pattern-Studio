export interface RoadmapStage {
  number: number;
  name: string;
  patterns: string[];
}

export const ROADMAP_STAGES: RoadmapStage[] = [
  {
    number: 1,
    name: 'Foundations',
    patterns: ['FND.CX', 'FND.BF', 'FND.SIM', 'FND.TST', 'FND.LNG'],
  },
  {
    number: 2,
    name: 'Arrays, hashing & sorting',
    patterns: ['ARR.AH', 'ARR.SO', 'ARR.MX', 'STR.BS', 'MAT.IN'],
  },
  {
    number: 3,
    name: 'Pointers, windows & prefix sums',
    patterns: ['ARR.TP', 'ARR.PS', 'ARR.SW', 'ARR.KD', 'ARR.CS', 'STR.AN'],
  },
  {
    number: 4,
    name: 'Binary search, stacks & recursion',
    patterns: ['SRC.BS', 'ARR.ST', 'ARR.QD', 'ARR.MS', 'FND.PRF', 'SRC.BT', 'MAT.BT'],
  },
  {
    number: 5,
    name: 'Linked lists, intervals, greedy & heaps',
    patterns: ['DS.LL', 'ARR.FS', 'SRC.IV', 'SRC.GR', 'DS.HP', 'DS.HS'],
  },
  {
    number: 6,
    name: 'Trees, tries & divide & conquer',
    patterns: ['DS.TR', 'DS.BST', 'DS.TRIE', 'SRC.DC'],
  },
  {
    number: 7,
    name: 'Graph basics',
    patterns: ['GRA.RP', 'GRA.DF', 'GRA.BF', 'GRA.TS', 'DS.UF', 'GRA.BP'],
  },
  {
    number: 8,
    name: 'Dynamic programming core',
    patterns: [
      'DP.TD', 'DP.LN', 'DP.GD', 'DP.KN', 'DP.SQ', 'DP.LS',
      'DP.ST', 'DP.CT', 'DP.PT', 'DP.IN', 'DP.TR', 'DP.SO',
    ],
  },
  {
    number: 9,
    name: 'Intermediate graphs, strings & math',
    patterns: [
      'GRA.SP', 'GRA.MS', 'STR.PL', 'STR.GR', 'STR.SQ', 'STR.MT',
      'STR.RP', 'MAT.NT', 'MAT.CB', 'MAT.EX', 'MAT.PR', 'DS.OR', 'DS.SD',
    ],
  },
  {
    number: 10,
    name: 'Advanced DP',
    patterns: ['DP.BM', 'DP.DG', 'DP.CN', 'DP.PB', 'DP.GM', 'DP.DAG', 'DP.DG2', 'DP.OP'],
  },
  {
    number: 11,
    name: 'Advanced graphs',
    patterns: ['GRA.CN', 'GRA.EU', 'GRA.FG', 'GRA.TA', 'GRA.FL', 'GRA.GM', 'GRA.SPC'],
  },
  {
    number: 12,
    name: 'Range queries & offline',
    patterns: ['QRY.RQ', 'QRY.BT', 'QRY.SG', 'QRY.LS', 'QRY.SQ', 'QRY.OF', 'QRY.HD'],
  },
  {
    number: 13,
    name: 'Advanced strings, math & search',
    patterns: [
      'SRC.TS', 'MAT.SC', 'MAT.GT', 'MAT.CN', 'SRC.BF', 'STR.HS',
      'MAT.GE', 'MAT.NM', 'STR.SF',
    ],
  },
  {
    number: 14,
    name: 'Optional tracks',
    patterns: ['TRK.SQ', 'TRK.CC', 'TRK.SH', 'TRK.JS', 'TRK.PD', 'TRK.IN'],
  },
];

export function tierLabel(tier?: number): 'Basic' | 'Core' | 'Pro' {
  const value = tier ?? 2;
  if (value <= 1) return 'Basic';
  if (value >= 4) return 'Pro';
  return 'Core';
}

export function localDay(date = new Date()): string {
  const y = date.getFullYear();
  const m = String(date.getMonth() + 1).padStart(2, '0');
  const d = String(date.getDate()).padStart(2, '0');
  return `${y}-${m}-${d}`;
}

export function newId(): string {
  return crypto.randomUUID();
}

export function safeUrl(value: unknown): string | null {
  if (typeof value !== 'string' || !value.trim()) return null;
  try {
    const parsed = new URL(value);
    if (parsed.protocol === 'https:' || parsed.protocol === 'http:') {
      return parsed.toString();
    }
  } catch {
    return null;
  }
  return null;
}

export function isSolvedResult(result?: string): boolean {
  return result === 'solved' || result === 'solved_with_hints' || result === 'solved_unaided';
}

export function formatGeneratedStatement(problem: Record<string, any>): string {
  const details = problem.details ?? {};
  const parts: string[] = [String(problem.statement ?? '')];
  const constraints = Array.isArray(details.constraints) ? details.constraints : [];
  if (constraints.length > 0) {
    parts.push(`Constraints\n${constraints.join('\n')}`);
  }
  const examples = Array.isArray(details.examples) ? details.examples : [];
  examples.forEach((ex: any, i: number) => {
    parts.push(
      `Example ${i + 1}\nInput:\n${ex.input ?? ''}\nOutput:\n${ex.output ?? ''}\nExplanation:\n${ex.explanation ?? ''}`,
    );
  });
  return parts.join('\n\n');
}

export function parsePasteAttempt(raw: string): Record<string, string> {
  const fields: Record<string, string> = {};
  const keys = [
    'PROBLEM_ID', 'TITLE', 'RECOGNITION', 'TIME', 'RESULT',
    'HINTS', 'CONFIDENCE', 'LANGUAGE', 'CODE', 'NOTES', 'DESCRIPTION',
  ];
  const re = new RegExp(`^(${keys.join('|')}):\\s*(.*)$`);
  let current: string | null = null;
  for (const line of raw.split(/\r?\n/)) {
    const m = re.exec(line);
    if (m) {
      current = m[1];
      fields[current] = m[2];
    } else if (current) {
      fields[current] = `${fields[current]}\n${line}`;
    }
  }
  return Object.fromEntries(
    Object.entries(fields).map(([k, v]) => [k, v.trim()]),
  );
}
