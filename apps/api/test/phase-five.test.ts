import {strict as assert} from 'node:assert';
import {test} from 'node:test';
import {openSources, parseMetadata} from '../src/sources.ts';
import {audit, coverageSeed} from '../src/coverage.ts';
import {classificationInput, classifyWithGemini} from '../src/classification.ts';

const cfPayload = {
  status: 'OK',
  result: {problems: [{
    contestId: 2014, index: 'A', name: 'Reference task', rating: 900,
    tags: ['binary search', 'future tag'], statement: 'never copy',
  }]},
};

test('source adapters keep reference metadata and reject partial snapshots', () => {
  assert.deepEqual(parseMetadata('codeforces', cfPayload), [{
    source: 'codeforces', source_id: '2014A', title: 'Reference task',
    url: 'https://codeforces.com/problemset/problem/2014/A',
    rating: 900, tags: ['binary search', 'future tag'],
  }]);
  assert.deepEqual(parseMetadata('atcoder', [{
    id: 'abc001_1', contest_id: 'abc001', title: 'A. Example',
  }]), [{
    source: 'atcoder', source_id: 'abc001_1', title: 'A. Example',
    url: 'https://atcoder.jp/contests/abc001/tasks/abc001_1', tags: [],
  }]);
  assert.throws(() => parseMetadata('codeforces', {status: 'FAILED', comment: 'limited'}));
  assert.throws(() => parseMetadata('atcoder', []));
  assert.throws(() => parseMetadata('atcoder', [{id: 'abc001_1', title: 'Missing contest'}]));
});

test('source refresh coalesces requests, enforces backoff, and retains the last good snapshot', async () => {
  let now = Date.UTC(2026, 11, 18);
  let response = cfPayload;
  const starts: number[] = [];
  const service = openSources(':memory:', {
    enabled: ['codeforces'], clock: () => now,
    request: async () => {
      starts.push(now);
      return Response.json(response);
    },
  });
  try {
    await Promise.all([service.refresh(), service.refresh()]);
    assert.equal(service.states().codeforces.status, 'fresh');
    assert.equal(starts.length, 1);
    await service.refresh();
    assert.equal(starts.length, 1);
    now += 86_400_000;
    response = {...cfPayload, status: 'FAILED'};
    await service.refresh();
    assert.equal(service.states().codeforces.status, 'stale');
    assert.equal(service.states().codeforces.problems.length, 1);
    now += 1999;
    await service.refresh();
    assert.equal(starts.length, 2);
    now++;
    response = cfPayload;
    await service.refresh();
    assert.equal(starts[2] - starts[1], 2000);
    assert.equal(service.states().codeforces.status, 'fresh');
    assert.equal(service.states().atcoder.status, 'disabled');
  } finally {
    service.close();
  }
});

test('manual refresh reserves only the requested enabled source', async () => {
  const requests: string[] = [];
  const service = openSources(':memory:', {
    enabled: ['codeforces', 'atcoder'],
    request: async (input) => {
      requests.push(String(input));
      return new Response('{}', {status: 500});
    },
  });
  try {
    await service.refresh(['atcoder']);
    assert.equal(requests.length, 1);
    assert.match(requests[0], /kenkoooo\.com/);
    assert.equal(service.states().codeforces.attempted_at, null);
  } finally {
    await service.close();
  }
});

test('audit distinguishes unavailable or stale feeds from confirmed unmapped tags', async () => {
  const seed = await coverageSeed();
  const service = openSources(':memory:', {enabled: ['codeforces'],
    request: async () => Response.json(cfPayload)});
  try {
    const disconnected = audit(seed, service.states());
    assert.equal(disconnected.sources.find(row => row.id === 'codeforces')?.unmapped, null);
    assert.equal(disconnected.sources.find(row => row.id === 'leetcode')?.mapped, 74);
    await service.refresh();
    const report = audit(seed, service.states());
    const cf = report.sources.find(row => row.id === 'codeforces');
    assert.equal(cf?.unmapped, 1);
    assert.equal(report.inbox.find(row => row.label === 'future tag')?.examples[0].source_id, '2014A');
    const resolved = audit(seed, service.states(), [
      {source: 'codeforces', label: 'future tag', status: 'mapped', node_id: 'ARR.SW.9'},
    ]);
    assert.equal(resolved.sources.find(row => row.id === 'codeforces')?.unmapped, 0);
  } finally {
    service.close();
  }
});

test('classification sends only selected fields and accepts only shared taxonomy IDs', async () => {
  const seed = await coverageSeed();
  const input = classificationInput({
    title: 'A window problem', statement: 'Longest contiguous window',
    code: 'solve()', language: 'cpp', notes: 'private', url: 'https://example.test',
  });
  let modelValue: unknown = {
    primary_subpattern: 'ARR.SW.9', secondary_subpatterns: ['ARR.SW.3'], confidence: 0.45,
  };
  const model = classifyWithGemini('key', 'stub', seed.nodes, async (_url, request) => {
    assert.doesNotMatch(String(request?.body), /private|example\.test/);
    assert.match(String(request?.body), /ARR\.SW\.9/);
    return Response.json({candidates: [{finishReason: 'STOP',
      content: {parts: [{text: JSON.stringify(modelValue)}]}}]});
  });
  assert.equal((await model(input)).primary_subpattern, 'ARR.SW.9');
  modelValue = {primary_subpattern: 'invented', secondary_subpatterns: [], confidence: 1};
  await assert.rejects(model(input), /taxonomy/);
});
