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
