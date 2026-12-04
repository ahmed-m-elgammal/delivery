// Small HTTP helpers shared by both routes. Every response is JSON, nothing is
// cached, and the shared secret is compared in constant time.

export interface AiBinding {
  run(model: string, input: unknown): Promise<unknown>;
}

export interface Env {
  AI: AiBinding;
  /** Set with `wrangler secret put INTERNAL_SHARED_SECRET`. Never in the repo. */
  INTERNAL_SHARED_SECRET?: string;
  /** Optional: absent means the Gemini adapter is switched off, not broken. */
  GEMINI_API_KEY?: string;
}

export function json(data: unknown, status = 200): Response {
  return new Response(JSON.stringify(data, null, 2), {
    status,
    headers: {
      'content-type': 'application/json; charset=utf-8',
      'cache-control': 'no-store',
    },
  });
}

export function fail(code: string, status: number, extra: Record<string, unknown> = {}): Response {
  return json({ error: code, ...extra }, status);
}

export function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === 'object' && value !== null && !Array.isArray(value);
}

/** Constant-time comparison, so a wrong secret cannot be found byte by byte. */
export function sameSecret(given: string, expected: string): boolean {
  const encoder = new TextEncoder();
  const a = encoder.encode(given);
  const b = encoder.encode(expected);
  let diff = a.length ^ b.length;
  for (let i = 0; i < b.length; i += 1) diff |= (a[i] ?? 0) ^ (b[i] ?? 0);
  return diff === 0;
}

/** A JSON body, or null when it is not an object (never a thrown parse error). */
export async function readJson(request: Request): Promise<Record<string, unknown> | null> {
  const type = (request.headers.get('content-type') ?? '').toLowerCase();
  if (!type.includes('application/json')) return null;
  try {
    const body: unknown = await request.json();
    return isRecord(body) ? body : null;
  } catch {
    return null;
  }
}

/** Text of a model reply, whatever shape the binding hands back. */
export function modelText(result: unknown): string {
  if (typeof result === 'string') return result;
  if (isRecord(result) && typeof result.response === 'string') return result.response;
  return '';
}

/**
 * The JSON object a model printed, or null. Small models wrap JSON in fences or
 * put a sentence before it, so the first "{" to the last "}" is taken; a reply
 * with no JSON in it is a failed reply, not an empty menu.
 */
export function jsonObjectFrom(text: string): Record<string, unknown> | null {
  const cleaned = text.replace(/```json/gi, '```');
  const start = cleaned.indexOf('{');
  const end = cleaned.lastIndexOf('}');
  if (start === -1 || end <= start) return null;
  try {
    const parsed: unknown = JSON.parse(cleaned.slice(start, end + 1));
    return isRecord(parsed) ? parsed : null;
  } catch {
    return null;
  }
}

export function modelJson(result: unknown): Record<string, unknown> | null {
  if (isRecord(result) && isRecord(result.response)) return result.response;
  return jsonObjectFrom(modelText(result));
}
