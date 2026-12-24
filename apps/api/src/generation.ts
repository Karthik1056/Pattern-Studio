export interface Problem {
  slot_index: number;
  title: string;
  statement: string;
  input: string;
  output: string;
  constraints: string;
  example: string;
}

export interface Node {
  id: string;
  name: string;
  definition: string;
  parent_id: string | null;
  kind: string;
  active: boolean;
}

export type Generate = (node: Node, parent: Node) => Promise<Problem[]>;

export class GenerationError extends Error {
  readonly status: number;
  constructor(status: number, message: string) {
    super(message);
    this.status = status;
  }
}

const fields = ['title', 'statement', 'input', 'output', 'constraints', 'example'] as const;
const limits = {
  title: 160, statement: 6000, input: 1200, output: 1200, constraints: 1500, example: 2500,
};
export const uuid = /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;

export function validateBatch(input: unknown): Problem[] {
  if (!input || typeof input !== 'object' || !('problems' in input) ||
      !Array.isArray(input.problems) || input.problems.length !== 10) {
    throw new GenerationError(502, 'Provider returned an incomplete practice set.');
  }
  const titles = new Set<string>();
  const slots = new Set<number>();
  const output: Problem[] = [];
  for (const item of input.problems) {
    if (!item || typeof item !== 'object' ||
        !Number.isInteger(item.slot_index) || item.slot_index < 1 || item.slot_index > 10 ||
        slots.has(item.slot_index)) {
      throw new GenerationError(502, 'Provider returned an invalid slot list.');
    }
    const problem = {slot_index: item.slot_index} as Problem;
    for (const field of fields) {
      const value = item[field];
      if (typeof value !== 'string' || !value.trim() || value.length > limits[field]) {
        throw new GenerationError(502, `Provider returned an invalid ${field}.`);
      }
      problem[field] = value.trim();
    }
    const normalized = problem.title.toLocaleLowerCase('en').replace(/[^a-z0-9]/g, '');
    if (!normalized || titles.has(normalized)) {
      throw new GenerationError(502, 'Provider returned duplicate or invalid titles.');
    }
    titles.add(normalized);
    slots.add(problem.slot_index);
    output.push(problem);
  }
  return output.sort((a, b) => a.slot_index - b.slot_index);
}

export function buildPrompt(node: Node, parent: Node): string {
  return [
    `Create ten original story-style coding practice problems for ${node.name}, within ${parent.name}.`,
    `The selected variant is described as: ${node.definition}`,
    'Slots 1–2 are template problems, 3–5 variations, 6–7 disguised problems, 8 a plausible trap requiring a different technique, 9 combines techniques, and 10 is a 35-minute timed problem.',
    'Include a short title, statement, input and output formats, constraints, and one internally checked input/output example. Keep solutions, approach hints, difficulty labels, and pattern names out of the problem text.',
    'Use original problem ideas and wording. Return the requested JSON only.',
  ].join('\n');
}

const responseSchema = {
  type: 'object',
  properties: {
    problems: {
      type: 'array',
      minItems: 10,
      maxItems: 10,
      items: {
        type: 'object',
        properties: {
          slot_index: {type: 'integer', minimum: 1, maximum: 10},
          ...Object.fromEntries(fields.map(field => [field, {type: 'string'}])),
        },
        required: ['slot_index', ...fields],
      },
    },
  },
  required: ['problems'],
};

export function gemini(apiKey: string, model: string, request: typeof fetch = fetch): Generate {
  if (!/^[a-zA-Z0-9_.-]+$/.test(model)) throw new Error('Invalid GEMINI_MODEL.');
  return async (node, parent) => {
    const body = JSON.stringify({
      contents: [{parts: [{text: buildPrompt(node, parent)}]}],
      generationConfig: {
        responseMimeType: 'application/json',
        responseJsonSchema: responseSchema,
        maxOutputTokens: 14000,
      },
    });
    const url = `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent`;
    const headers = {'content-type': 'application/json', 'x-goog-api-key': apiKey};
    const deadline = AbortSignal.timeout(42_000);
    try {
      let reply = await request(url, {method: 'POST', headers, body, signal: deadline});
      if (reply.status === 503) {
        await reply.body?.cancel();
        await new Promise(resolve => setTimeout(resolve, 750));
        reply = await request(url, {method: 'POST', headers, body, signal: deadline});
      }
      if (reply.status === 429) throw new GenerationError(429, 'Provider quota reached.');
      if (!reply.ok) throw new GenerationError(503, 'Problem generation is temporarily unavailable.');
      const payload = await reply.json();
      const candidate = payload.candidates?.[0];
      if (candidate?.finishReason !== 'STOP') throw new GenerationError(502, 'The provider did not complete the set.');
      const text = candidate.content?.parts?.filter((part: {thought?: boolean}) => !part.thought)
        .map((part: {text?: string}) => part.text ?? '').join('');
      return validateBatch(JSON.parse(text ?? ''));
    } catch (error) {
      if (error instanceof GenerationError) throw error;
      if (deadline.aborted) throw new GenerationError(504, 'The provider timed out.');
      throw new GenerationError(502, 'The provider did not return a valid practice set.');
    }
  };
}
