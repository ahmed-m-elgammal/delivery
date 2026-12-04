import { parseRange } from './range.ts';

export interface R2ObjectLike {
  size: number;
  httpEtag: string;
  body?: ReadableStream | null;
}

export interface R2BucketLike {
  head(key: string): Promise<R2ObjectLike | null>;
  get(key: string, options?: { range?: { offset: number; length: number } }): Promise<R2ObjectLike | null>;
}

export interface Env {
  MAP_TILES: R2BucketLike;
  ALLOWED_ORIGIN?: string;
}

/** Only archives named like `arish.pmtiles` can be read; no path tricks, no listing. */
const FILE = /^\/tiles\/([a-z0-9][a-z0-9-]{0,40})\.pmtiles$/;
const CACHE_SECONDS = 86400;

function cors(env: Env): Record<string, string> {
  return {
    'access-control-allow-origin': env.ALLOWED_ORIGIN || '*',
    'access-control-allow-methods': 'GET, HEAD, OPTIONS',
    'access-control-allow-headers': 'range, if-match',
    'access-control-expose-headers': 'etag, content-range, content-length, accept-ranges',
    'access-control-max-age': '86400',
    vary: 'origin',
  };
}

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    const headers = cors(env);
    if (request.method === 'OPTIONS') return new Response(null, { status: 204, headers });
    if (request.method !== 'GET' && request.method !== 'HEAD') {
      return new Response('method not allowed', { status: 405, headers });
    }
    const match = FILE.exec(new URL(request.url).pathname);
    if (!match) return new Response('not found', { status: 404, headers });
    const key = `${match[1]}.pmtiles`;

    const head = await env.MAP_TILES.head(key);
    if (!head) return new Response('not found', { status: 404, headers });

    const base = {
      ...headers,
      'accept-ranges': 'bytes',
      etag: head.httpEtag,
      'content-type': 'application/octet-stream',
      'cache-control': `public, max-age=${CACHE_SECONDS}`,
    };
    const range = parseRange(request.headers.get('range'), head.size);
    if (range === 'invalid') {
      return new Response('range not satisfiable', {
        status: 416,
        headers: { ...base, 'content-range': `bytes */${head.size}` },
      });
    }
    const length = range ? range.length : head.size;
    const status = range ? 206 : 200;
    const responseHeaders: Record<string, string> = { ...base, 'content-length': String(length) };
    if (range) responseHeaders['content-range'] = `bytes ${range.offset}-${range.offset + range.length - 1}/${head.size}`;
    if (request.method === 'HEAD') return new Response(null, { status, headers: responseHeaders });

    const object = await env.MAP_TILES.get(key, range ? { range } : undefined);
    if (!object?.body) return new Response('not found', { status: 404, headers });
    return new Response(object.body, { status, headers: responseHeaders });
  },
};
