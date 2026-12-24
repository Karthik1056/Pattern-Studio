import {readFile} from 'node:fs/promises';
import {audit, coverageSeed} from './coverage.ts';
import type {Decision} from './coverage.ts';
import {openSources, sourceNames} from './sources.ts';

const flags = new Set(['--refresh', '--require-fresh', '--resolutions', '--database']);
const values = new Map<string, string | true>();
for (let i = 2; i < process.argv.length; i++) {
  const arg = process.argv[i];
  if (!flags.has(arg)) throw new Error(`Unknown audit option: ${arg}.`);
  if (arg === '--resolutions' || arg === '--database') {
    const value = process.argv[++i];
    if (!value || value.startsWith('--')) throw new Error(`${arg} needs a file path.`);
    values.set(arg, value);
  } else {
    values.set(arg, true);
  }
}
const seed = await coverageSeed();
const decisionPath = values.get('--resolutions');
const decisions = typeof decisionPath === 'string'
  ? JSON.parse(await readFile(decisionPath, 'utf8')) as Decision[] : [];
if (!Array.isArray(decisions) || decisions.some(d => !d || typeof d.source !== 'string' ||
  typeof d.label !== 'string' || (d.status === 'ignored' ? !d.reason?.trim()
    : d.status !== 'mapped' || !seed.nodes.some(n => n.id === d.node_id)))) {
  throw new Error('Invalid exported mapping decisions.');
}
const database = values.get('--database');
const sources = openSources(typeof database === 'string' ? database : process.env.SOURCE_DB_PATH || ':memory:',
  {enabled: sourceNames});
try {
  if (values.has('--refresh')) await sources.refresh();
  const result = audit(seed, sources.states(), decisions);
  process.stdout.write(JSON.stringify(result, null, 2) + '\n');
  const documented = new Set(seed.recognition.unmapped.map(item => `${item.source}:${item.label}`));
  const unexpected = result.inbox.some(item => item.observed &&
    (item.source === 'leetcode' ||
     item.source === 'codeforces' && !documented.has(`${item.source}:${item.label}`)));
  if (unexpected || (values.has('--require-fresh') &&
      result.sources.some(s => sourceNames.some(id => id === s.id) && s.status !== 'fresh'))) {
    process.exitCode = 1;
  }
} finally {
  await sources.close();
}
