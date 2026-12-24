import type { ProblemSection } from './types';

function normalizeHeading(line: string): string {
  let value = line.trim();
  value = value.replace(/^#{1,6}\s+/, '');
  value = value.replace(/\*\*/g, '').replace(/__/g, '').trim();
  if (value.endsWith(':')) value = value.slice(0, -1).trim();
  return value;
}

function titleCase(value: string): string {
  return value
    .split(/\s+/)
    .filter(Boolean)
    .map((part) =>
      part.length === 1
        ? part.toUpperCase()
        : part[0].toUpperCase() + part.slice(1).toLowerCase(),
    )
    .join(' ');
}

const CONSTRAINTS_RE = /^constraints?$/i;
const EXAMPLE_RE = /^(?:example|sample)(?:\s+\d+)?$/i;
const HINT_RE = /^hints?$/i;
const HINT_INLINE_RE = /^(?:\*\*|__)?hints?(?:\*\*|__)?\s*:\s*.+$/i;
const IO_RE = /^(?:input|output)(?:\s+format)?$/i;

/**
 * Mirrors Flutter `parseProblemSections`: splits Question, Constraints, and
 * Example 1/2/3 into distinct neobrutalist boxes while dropping standalone
 * Hint, Input, and Output format sections.
 */
export function parseProblemSections(raw: string): ProblemSection[] {
  const text = raw.trim();
  if (!text) return [];
  const lines = text.split(/\r?\n/);
  const sections: ProblemSection[] = [];
  let kind: 'question' | 'constraints' | 'example' | 'drop' = 'question';
  let title = 'Question';
  let buffer: string[] = [];

  const flush = () => {
    if (kind !== 'drop') {
      const body = buffer.join('\n').trim();
      if (body) sections.push({ kind, title, body });
    }
    buffer = [];
  };

  for (const line of lines) {
    const normalized = normalizeHeading(line);
    const isShort = normalized.length > 0 && normalized.length <= 32;
    if (isShort && HINT_RE.test(normalized)) {
      flush();
      kind = 'drop';
      title = '';
      continue;
    }
    if (HINT_INLINE_RE.test(line.trim())) {
      continue;
    }
    if (isShort && CONSTRAINTS_RE.test(normalized)) {
      flush();
      kind = 'constraints';
      title = 'Constraints';
      continue;
    }
    if (isShort && EXAMPLE_RE.test(normalized)) {
      flush();
      kind = 'example';
      title = titleCase(normalized);
      continue;
    }
    if (isShort && kind !== 'example' && IO_RE.test(normalized)) {
      flush();
      kind = 'drop';
      title = '';
      continue;
    }
    buffer.push(line);
  }
  flush();
  return sections;
}

export function unescapeMd(line: string): string {
  return line.replace(/\\([\\`*_\[\]<>])/g, '$1');
}

export function parseReportMarkdown(markdown: string): {
  title: string | null;
  sections: Array<{ title: string; lines: string[] }>;
} {
  let reportTitle: string | null = null;
  const sections: Array<{ title: string; lines: string[] }> = [];
  let currentTitle: string | null = null;
  let currentLines: string[] = [];

  const flush = () => {
    if (currentTitle !== null) {
      sections.push({ title: currentTitle, lines: currentLines });
    }
    currentLines = [];
  };

  for (const raw of markdown.split('\n')) {
    const line = raw.trim();
    if (line.startsWith('# ')) {
      reportTitle = unescapeMd(line.slice(2).trim());
    } else if (line.startsWith('## ')) {
      flush();
      currentTitle = unescapeMd(line.slice(3).trim());
    } else if (line) {
      currentLines.push(
        line.startsWith('- ')
          ? `• ${unescapeMd(line.slice(2))}`
          : unescapeMd(line),
      );
    }
  }
  flush();
  return { title: reportTitle, sections };
}
