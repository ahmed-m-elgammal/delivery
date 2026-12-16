export interface R2Body {
  body: ReadableStream | null;
  httpMetadata?: { contentType?: string };
  /** The object's own tag. A key carries a fresh uuid per upload, so this is stable for ever. */
  httpEtag?: string;
}

export interface R2Like {
  put(key: string, value: ArrayBuffer, options: { httpMetadata: { contentType: string } }): Promise<unknown>;
  /**
   * `onlyIf` passes the browser's own validators to R2: a matching If-None-Match
   * answers an object with no body, which is a 304 and no bytes on the wire.
   */
  get(key: string, options?: { onlyIf?: Headers }): Promise<R2Body | null>;
  delete(key: string): Promise<void>;
}

/**
 * The slice of Cloudflare's Cache API this worker uses, so a test can stand in a
 * Map for the edge and prove what is stored and what is purged.
 */
export interface CacheLike {
  match(request: Request): Promise<Response | undefined>;
  put(request: Request, response: Response): Promise<void>;
  delete(request: Request): Promise<boolean>;
}

/** The worker's ExecutionContext, as far as this worker needs it. */
export interface Ctx {
  waitUntil(promise: Promise<unknown>): void;
}

export interface Env {
  MENU_PHOTOS: R2Like;
  MENU_AI: { fetch(request: Request): Promise<Response> };
  SUPABASE_URL: string;
  SUPABASE_ANON_KEY: string;
  ALLOWED_ORIGIN: string;
  /** Worker secret, `wrangler secret put INTERNAL_SHARED_SECRET`. Never in the repo. */
  INTERNAL_SHARED_SECRET?: string;
  /** Neurons a vendor account may reserve per UTC day. wrangler.toml vars. */
  DAILY_NEURON_BUDGET?: string;
  /** The largest single operation, above the worst dense page. wrangler.toml vars. */
  OPERATION_NEURON_CEILING?: string;
  /** "on" turns the translate route on. Off until Ali has read its Arabic refusal. */
  TRANSLATE_ROUTE?: string;
  /** Stand-in for the edge cache; unset uses Cloudflare's. */
  PHOTO_CACHE?: CacheLike;
}

/** The edge cache: the one in the environment for a test, Cloudflare's otherwise. */
export function photoCache(env: Env): CacheLike | null {
  if (env.PHOTO_CACHE) return env.PHOTO_CACHE;
  return typeof caches === 'undefined' ? null : (caches.default as CacheLike);
}

/**
 * Every route needs the caller's Supabase bearer token and nothing rides on
 * cookies, so an open origin gives a page on another site nothing it could not
 * already do with the token. ALLOWED_ORIGIN narrows it when it is set.
 */
export function allowedOrigin(env: Env): string {
  return env.ALLOWED_ORIGIN || '*';
}

export function corsHeaders(env: Env): Record<string, string> {
  return {
    'access-control-allow-origin': allowedOrigin(env),
    // x-vendor-id is the store the dashboard is acting for (see auth.ts). A
    // browser sends it only after asking this preflight, so it has to be named.
    'access-control-allow-headers': 'authorization, content-type, x-vendor-id',
    'access-control-allow-methods': 'GET, POST, DELETE, OPTIONS',
    vary: 'origin',
  };
}

export function json(env: Env, data: unknown, status = 200): Response {
  return new Response(JSON.stringify(data), {
    status,
    headers: { 'content-type': 'application/json; charset=utf-8', 'cache-control': 'no-store', ...corsHeaders(env) },
  });
}

export function fail(env: Env, code: string, status: number, extra: Record<string, unknown> = {}): Response {
  return json(env, { error: code, ...extra }, status);
}
