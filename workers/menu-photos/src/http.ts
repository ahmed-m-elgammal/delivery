export interface R2Body {
  body: ReadableStream | null;
  httpMetadata?: { contentType?: string };
}

export interface R2Like {
  put(key: string, value: ArrayBuffer, options: { httpMetadata: { contentType: string } }): Promise<unknown>;
  get(key: string): Promise<R2Body | null>;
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
}

export function corsHeaders(env: Env): Record<string, string> {
  return {
    'access-control-allow-origin': env.ALLOWED_ORIGIN,
    'access-control-allow-headers': 'authorization, content-type',
    'access-control-allow-methods': 'GET, POST, OPTIONS',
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
