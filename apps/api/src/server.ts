import {timingSafeEqual} from 'node:crypto';
import {createServer} from 'node:http';
import type {IncomingMessage, ServerResponse} from 'node:http';
import {openBudget} from './budget.ts';
import {gemini, GenerationError, uuid} from './generation.ts';
import {classifyWithGemini, classificationInput} from './classification.ts';
import {audit, coverageSeed} from './coverage.ts';
import {openSources, sourceNames} from './sources.ts';
import type {Source} from './sources.ts';

function positiveInteger(name: string, fallback: number): number {
  const value = Number(process.env[name] ?? fallback);
  if (!Number.isSafeInteger(value) || value < 1) throw new Error(`Invalid ${name}.`);
  return value;
}

const appToken = process.env.APP_TOKEN ?? '';
const apiKey = process.env.GEMINI_API_KEY ?? '';
if (appToken.length < 24) {
  throw new Error('Configure APP_TOKEN (at least 24 characters).');
}
const budget = openBudget(process.env.PROXY_DB_PATH || './generation.sqlite', {
  dailyGenerations: positiveInteger('DAILY_GENERATION_LIMIT', 5),
  dailySpend: positiveInteger('DAILY_SPEND_LIMIT_MICRO_USD', 250000),
  callReserve: positiveInteger('RESERVED_CALL_COST_MICRO_USD', 50000),
});
const model = process.env.GEMINI_MODEL || 'gemini-3.5-flash-lite';
const providerFetch: typeof fetch = async (url, config) => {
  budget.beforeProviderCall();
  return fetch(url, config);
};
const seed = await coverageSeed();
const generate = apiKey ? gemini(apiKey, model, providerFetch) : null;
const classify = apiKey ? classifyWithGemini(apiKey, model, seed.nodes, providerFetch) : null;
const nodes = new Map(seed.nodes.map(node => [node.id, node]));
const enabledSources = sourceNames.filter(source => process.env[`SYNC_${source.toUpperCase()}`] === 'true');
const sources = openSources(process.env.SOURCE_DB_PATH || './sources.sqlite', {enabled: enabledSources});
let classifying = false;
const expectedToken = Buffer.from(`Bearer ${appToken}`);

function authorized(request: IncomingMessage): boolean {
  const supplied = Buffer.from(request.headers.authorization ?? '');
  return supplied.length === expectedToken.length && timingSafeEqual(supplied, expectedToken);
}

async function readInput(request: IncomingMessage, max = 8192): Promise<Record<string, unknown>> {
  const chunks: Buffer[] = [];
  let size = 0;
  for await (const chunk of request.iterator({destroyOnReturn: false})) {
    size += chunk.length;
    if (size > max) {
      request.resume();
      throw new GenerationError(413, 'Request is too large.');
    }
    chunks.push(chunk);
  }
  try {
    const body = JSON.parse(Buffer.concat(chunks).toString('utf8'));
    if (body && typeof body === 'object' && !Array.isArray(body)) return body;
  } catch {
    // A malformed or incomplete body is returned as a client error.
  }
  throw new GenerationError(400, 'A JSON object is required.');
}

function send(response: ServerResponse, status: number, data: object) {
  response.writeHead(status, {'content-type': 'application/json', 'cache-control': 'no-store'});
  response.end(JSON.stringify(data));
}

const server = createServer({requestTimeout: 15000, headersTimeout: 10000}, async (request, response) => {
  try {
    if (request.method === 'GET' && request.url === '/health') {
      send(response, 200, {status: 'ok'});
      return;
    }
    const url = new URL(request.url || '/', 'http://localhost');
    const route = `${request.method} ${url.pathname}`;
    if (!['POST /api/generate', 'POST /api/classify', 'GET /api/coverage',
      'POST /api/coverage/refresh', 'GET /api/metadata'].includes(route)) {
      send(response, 404, {error: 'Route not found.'});
      return;
    }
    if (!authorized(request)) throw new GenerationError(401, 'Unauthorized.');
    if (route === 'GET /api/coverage' || route === 'POST /api/coverage/refresh') {
      if (route.startsWith('POST')) {
        const selected = url.searchParams.getAll('source') as Source[];
        if (selected.length > sourceNames.length || selected.some(source => !sourceNames.includes(source))) {
          throw new GenerationError(400, 'Choose a valid metadata source.');
        }
        await sources.refresh(selected.length ? selected : undefined);
      }
      send(response, 200, audit(seed, sources.states()));
      return;
    }
    if (route === 'GET /api/metadata') {
      const source = url.searchParams.get('source') as Source | null;
      if (!source || !sourceNames.includes(source)) throw new GenerationError(400, 'Choose a metadata source.');
      const query = (url.searchParams.get('q') ?? '').trim().toLowerCase();
      if (query.length > 120) throw new GenerationError(400, 'The search is too long.');
      const snapshot = sources.states()[source];
      const matches = snapshot.problems.filter(p =>
        !query || p.title.toLowerCase().includes(query) || p.source_id.toLowerCase().includes(query) ||
        p.tags.some(tag => tag.includes(query)));
      const {status, fetched_at} = snapshot;
      send(response, 200, {status, fetched_at, total: matches.length, problems: matches.slice(0, 30)});
      return;
    }
    if (route === 'POST /api/classify') {
      if (!classify) throw new GenerationError(503, 'Hosted label suggestions are disabled.');
      const input = classificationInput(await readInput(request, 96 * 1024));
      if (classifying) throw new GenerationError(429, 'A label suggestion is already in progress.');
      classifying = true;
      try {
        send(response, 200, await classify(input));
      } finally {
        classifying = false;
      }
      return;
    }
    if (!generate) throw new GenerationError(503, 'Hosted generation is disabled.');
    const {request_id: id, node_id: nodeId} = await readInput(request);
    const node = typeof nodeId === 'string' ? nodes.get(nodeId) : undefined;
    const parent = node?.parent_id ? nodes.get(node.parent_id) : undefined;
    if (typeof id !== 'string' || !uuid.test(id) || !node?.active || node.kind !== 'subpattern' || !parent) {
      throw new GenerationError(400, 'A valid request ID and active sub-pattern are required.');
    }
    const {cached, started} = budget.start(id, node.id);
    try {
      const problems = cached ?? await generate(node, parent);
      if (!cached) budget.finish(id, started, problems);
      send(response, 200, {request_id: id, node_id: node.id, problems});
    } catch (error) {
      if (!cached) budget.finish(id, started, null);
      throw error;
    }
  } catch (error) {
    if (!response.headersSent && !response.destroyed) {
      if (error instanceof GenerationError) send(response, error.status, {error: error.message});
      else send(response, 503, {error: 'The proxy is temporarily unavailable.'});
    }
  }
});
function refreshSources() {
  void sources.refresh().catch(() => console.warn('Could not update metadata snapshots.'));
}
const sourceTimer = enabledSources.length ? setInterval(refreshSources, 60_000) : null;
if (sourceTimer) refreshSources();
server.on('close', () => {
  if (sourceTimer) clearInterval(sourceTimer);
  budget.close();
  void sources.close().catch(() => console.warn('Could not close metadata storage.'));
});
server.listen(positiveInteger('PORT', 3000), process.env.HOST || '127.0.0.1');
