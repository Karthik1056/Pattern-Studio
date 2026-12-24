const supportedMethods = new Set(['GET', 'HEAD', 'POST', 'PUT', 'PATCH', 'DELETE']);
const pathPattern = /^[a-zA-Z0-9_-]+(?:\/[a-zA-Z0-9_.:%-]+)*$/;
const prefix = '/api/pattern-studio/';
const privateHeaders = { 'cache-control': 'private, no-store' };

function error(status, message) {
  return Response.json({ error: message }, { status, headers: privateHeaders });
}

function upstreamOrigin() {
  try {
    const url = new URL(process.env.PATTERN_STUDIO_API_ORIGIN);
    if (url.protocol === 'https:' && !url.username && !url.password &&
        url.pathname === '/' && !url.search && !url.hash) {
      return url;
    }
  } catch {
    // Configuration errors are reported without exposing the upstream.
  }
  return null;
}

export default {
  async fetch(request) {
    if (!supportedMethods.has(request.method)) return error(405, 'Method not allowed.');

    const incoming = new URL(request.url);
    const paths = incoming.pathname.startsWith(prefix)
      ? [incoming.pathname.slice(prefix.length)]
      : incoming.searchParams.getAll('patternPath');
    const path = paths[0];
    if (paths.length !== 1 || !pathPattern.test(path ?? '') ||
        path.split('/').some(part => part === '.' || part === '..' || /%(?:2e|2f|5c|25)/i.test(part))) {
      return error(404, 'Route not found.');
    }

    const target = upstreamOrigin();
    if (!target || target.origin === incoming.origin) {
      return error(503, 'Practice service is not configured.');
    }
    target.pathname = prefix + path;
    incoming.searchParams.delete('patternPath');
    target.search = incoming.searchParams.toString();

    const headers = new Headers();
    for (const key of ['accept', 'authorization', 'content-type']) {
      const value = request.headers.get(key);
      if (value) headers.set(key, value);
    }

    try {
      const upstream = await fetch(target, {
        method: request.method,
        headers,
        redirect: 'manual',
        signal: AbortSignal.timeout(60_000),
        ...(request.body ? { body: request.body, duplex: 'half' } : {}),
      });
      if (upstream.status >= 300 && upstream.status < 400) {
        return error(502, 'Practice service returned an unexpected redirect.');
      }
      const responseHeaders = new Headers(privateHeaders);
      for (const key of ['content-type', 'retry-after']) {
        const value = upstream.headers.get(key);
        if (value) responseHeaders.set(key, value);
      }
      return new Response(upstream.body, { status: upstream.status, headers: responseHeaders });
    } catch {
      return error(502, 'Practice service is unavailable.');
    }
  },
};
