import assert from 'node:assert/strict';
import {test} from 'node:test';
import {buildPrompt, gemini, validateBatch} from '../src/generation.ts';
import type {Node} from '../src/generation.ts';

const node: Node = {
  id: 'ARR.SW.9', name: 'Multi-constraint window', definition: 'Maintain two constraints.',
  kind: 'subpattern', active: true, parent_id: 'ARR.SW',
};
const parent: Node = {...node, id: 'ARR.SW', name: 'Sliding window', kind: 'pattern'};
const sample = () => ({problems: Array.from({length: 10}, (_, i) => ({
  slot_index: i + 1, title: `Problem ${i + 1}`, statement: 'Find a safe period.',
  input: 'Daily readings.', output: 'The maximum length.', constraints: 'n ≤ 100000',
  example: 'Input 1 2; output 2.',
}))});

test('validates and sorts a complete ten-slot set', () => {
  const data = sample();
  data.problems.reverse();
  assert.deepEqual(validateBatch(data).map(p => p.slot_index), [1,2,3,4,5,6,7,8,9,10]);
  assert.match(buildPrompt(node, parent), /35-minute timed problem/);
});

test('rejects duplicate slots, duplicate titles, and incomplete and blank outputs', () => {
  const badSlot = sample();
  badSlot.problems[0].slot_index = 2;
  const badTitle = sample();
  badTitle.problems[0].title = badTitle.problems[1].title;
  const badOutput = sample();
  badOutput.problems[0].output = ' ';
  for (const value of [badSlot, badTitle, badOutput, {problems: []}]) {
    assert.throws(() => validateBatch(value), {status: 502});
  }
});

test('strict structured request, bounded retry on busy, and validation on response', async () => {
  let calls = 0;
  const transport: typeof fetch = async (url, options) => {
    assert.match(String(url), /models\/test-model:generateContent$/);
    const payload = JSON.parse(options?.body as string);
    assert.equal(payload.generationConfig.responseMimeType, 'application/json');
    assert.equal(payload.generationConfig.responseJsonSchema.properties.problems.minItems, 10);
    assert.match(payload.contents[0].parts[0].text, /Multi-constraint window/);
    if (++calls === 1) return new Response('', {status: 503});
    return Response.json({
      candidates: [{finishReason: 'STOP', content: {
        parts: [{thought: true, text: 'internal'}, {text: JSON.stringify(sample())}],
      }}],
    });
  };
  assert.equal((await gemini('fixture-key', 'test-model', transport)(node, parent)).length, 10);
  assert.equal(calls, 2);
});

test('quota error makes no automatic provider retry', async () => {
  let calls = 0;
  const transport: typeof fetch = async () => {
    calls++;
    return new Response('', {status: 429});
  };
  await assert.rejects(gemini('fixture-key', 'test-model', transport)(node, parent), {status: 429});
  assert.equal(calls, 1);
});
