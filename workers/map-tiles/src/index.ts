import { parseRangeSpec } from './range.ts';

export interface R2ObjectLike {
  size: number;
  httpEtag: string;
  range?: { offset: number; length: number };
  body?: ReadableStream | null;
}

export interface R2BucketLike {
  get(
    key: string,
    options?: { range?: { offset?: number; length?: number; suffix?: number }; onlyIf?: Headers },
  ): Promise<R2ObjectLike | null>;
}

export interface CacheLike {
  match(request: Request): Promise<Response | undefined>;
  put(request: Request, response: Response): Promise<void>;
}

export interface Env {
  MAP_TILES: R2BucketLike;
  ALLOWED_ORIGIN?: string;
  /**
   * The archive a bare /assets answers with. A variable, not a newest-file
   * rule: a rule that guesses would one day follow a bad upload silently.
   */
  ARCHIVE_KEY?: string;
}

export interface Ctx {
  waitUntil(promise: Promise<unknown>): void;
}

/**
 * Only these paths can be read, no path tricks, no listing:
 *   /tiles/arish-20261203.pmtiles      -> tiles/arish-20261203.pmtiles
 *   /assets/fonts/<font>/<a>-<b>.pbf   -> assets/fonts/...
 *   /assets/sprites/v4/light@2x.png    -> assets/sprites/...
 *   /assets                            -> the archive named by ARCHIVE_KEY
 *
 * The bare /assets route is a compatibility shim and is NOT the address to
 * build against. Builds already in the field carry
 * MAP_TILES_URL=<worker>/assets because the repository variable was set to the
 * assets root instead of the archive, and the picker opens the archive at that
 * exact URI with no path appended - so those builds asked for /assets and got a
 * 404, which drew no map. The intended address is
 * <worker>/tiles/arish-<YYYYMMDD>.pmtiles; keep this route only while those
 * builds are installed.
 */
const TILE = /^\/tiles\/([a-z0-9][a-z0-9-]{0,40}\.pmtiles)$/;
const FONT = /^\/assets\/(fonts\/[A-Za-z0-9 -]{1,60}\/\d{1,5}-\d{1,5}\.pbf)$/;
const SPRITE = /^\/assets\/(sprites\/v\d\/[a-z0-9]{1,20}(?:@2x)?\.(?:json|png))$/;
const VERSIONED = /-\d{8}\.pmtiles$/;
const YEAR = 31536000;
const MAX_CACHED_BYTES = 4 * 1024 * 1024;

function cors(env: Env): Record<string, string> {
  return {
    'access-control-allow-origin': env.ALLOWED_ORIGIN || '*',
    'access-control-allow-methods': 'GET, HEAD, OPTIONS',
    'access-control-allow-headers': 'range, if-none-match',
    'access-control-expose-headers': 'etag, content-range, content-length, accept-ranges',
    'access-control-max-age': '86400',
    vary: 'origin',
  };
}

function resolveKey(pathname: string, archiveKey?: string): string | null {
  let path: string;
  try {
    path = decodeURIComponent(pathname);
  } catch {
    return null;
  }
  const tile = TILE.exec(path);
  if (tile) return `tiles/${tile[1]}`;
  const asset = FONT.exec(path) ?? SPRITE.exec(path);
  if (asset) return `assets/${asset[1]}`;
  // the shim: only the exact path, never a prefix, and only for a key that is
  // itself a tile path, so the variable cannot be pointed at a font or a sprite
  if (path === '/assets') {
    const key = (archiveKey ?? '').trim();
    return TILE.exec(`/${key}`) ? key : null;
  }
  return null;
}

function contentType(key: string): string {
  if (key.endsWith('.pbf')) return 'application/x-protobuf';
  if (key.endsWith('.json')) return 'application/json';
  if (key.endsWith('.png')) return 'image/png';
  return 'application/octet-stream';
}

function cacheControl(key: string): string {
  if (VERSIONED.test(key)) return `public, max-age=${YEAR}, immutable`;
  if (key.startsWith('assets/')) return 'public, max-age=86400';
  return 'public, max-age=300';
}

function etagMatches(header: string | null, etag: string): boolean {
  if (!header) return false;
  if (header.trim() === '*') return true;
  const weak = (v: string) => v.trim().replace(/^W\//, '');
  return header.split(',').some((v) => weak(v) === weak(etag));
}

function fail(status: number, headers: Record<string, string>, text: string): Response {
  return new Response(text, { status, headers: { ...headers, 'cache-control': 'no-store' } });
}

export async function handle(request: Request, env: Env, ctx: Ctx, cache: CacheLike | null): Promise<Response> {
  const headers = cors(env);
  if (request.method === 'OPTIONS') return new Response(null, { status: 204, headers });
  if (request.method !== 'GET' && request.method !== 'HEAD') return fail(405, headers, 'method not allowed');
  const url = new URL(request.url);
  const key = resolveKey(url.pathname, env.ARCHIVE_KEY);
  if (!key) return fail(404, headers, 'not found');

  const rangeHeader = request.headers.get('range');
  const spec = parseRangeSpec(rangeHeader);
  if (spec === 'invalid') return fail(416, headers, 'range not satisfiable');
  const isHead = request.method === 'HEAD';
  const ifNoneMatch = request.headers.get('if-none-match');
  const base: Record<string, string> = {
    ...headers,
    'accept-ranges': 'bytes',
    'content-type': contentType(key),
    'cache-control': cacheControl(key),
  };

  // Edge cache: one entry per URL and byte range. cache.put refuses a 206, so a
  // slice is stored as a 200 that carries its content-range in a header.
  const cacheKey = new Request(`${url.origin}${url.pathname}?range=${encodeURIComponent(rangeHeader ?? 'all')}`);
  if (cache) {
    try {
      const hit = await cache.match(cacheKey);
      if (hit) {
        const etag = hit.headers.get('etag') ?? '';
        const h = { ...base, etag, 'x-cache': 'HIT' };
        if (etagMatches(ifNoneMatch, etag)) return new Response(null, { status: 304, headers: h });
        const cr = hit.headers.get('x-content-range');
        const out: Record<string, string> = { ...h, 'content-length': hit.headers.get('content-length') ?? '' };
        if (!out['content-length']) delete out['content-length'];
        if (cr) out['content-range'] = cr;
        return new Response(isHead ? null : hit.body, { status: cr ? 206 : 200, headers: out });
      }
    } catch {
      // a broken cache must never break the map
    }
  }

  let object: R2ObjectLike | null;
  try {
    const onlyIf = new Headers();
    const m = request.headers.get('if-none-match');
    if (m) onlyIf.set('if-none-match', m);
    object = await env.MAP_TILES.get(key, { ...(spec ? { range: spec } : {}), onlyIf });
  } catch (error) {
    const message = error instanceof Error ? error.message : '';
    if (spec && /range|satisf|10039/i.test(message)) return fail(416, headers, 'range not satisfiable');
    return fail(502, headers, 'storage error');
  }
  if (!object) return fail(404, headers, 'not found');
  const etag = object.httpEtag;
  if (!object.body) {
    // an If-None-Match that matches: nothing to send
    return new Response(null, { status: 304, headers: { ...base, etag } });
  }

  const out: Record<string, string> = { ...base, etag };
  let status = 200;
  let length = object.size;
  if (spec) {
    const r = object.range ?? { offset: 0, length: object.size };
    status = 206;
    length = r.length;
    out['content-range'] = `bytes ${r.offset}-${r.offset + r.length - 1}/${object.size}`;
  }
  out['content-length'] = String(length);

  if (isHead) {
    await object.body.cancel().catch(() => undefined);
    return new Response(null, { status, headers: out });
  }
  const response = new Response(object.body, { status, headers: out });
  if (cache && length <= MAX_CACHED_BYTES && (spec || key.startsWith('assets/'))) {
    const stored = new Response(response.clone().body, {
      status: 200,
      headers: {
        etag,
        'content-length': String(length),
        'cache-control': cacheControl(key),
        ...(out['content-range'] ? { 'x-content-range': out['content-range'] } : {}),
      },
    });
    ctx.waitUntil(cache.put(cacheKey, stored).catch(() => undefined));
  }
  return response;
}

export default {
  async fetch(request: Request, env: Env, ctx: Ctx): Promise<Response> {
    try {
      const cache = (globalThis as unknown as { caches?: { default?: CacheLike } }).caches?.default ?? null;
      return await handle(request, env, ctx, cache);
    } catch {
      return fail(503, cors(env), 'unavailable');
    }
  },
};
