// Small HTTP helpers shared by both routes. Every response is JSON, nothing is
// cached, and the shared secret is compared in constant time.

export interface AiBinding {
  run(model: string, input: unknown): Promise<unknown>;
}

export interface Env {
  AI: AiBinding;
  /** Set with `wrangler secret put INTERNAL_SHARED_SECRET`. Never in the repo. */
  INTERNAL_SHARED_SECRET?: string;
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

/**
 * Text of a model reply, whatever shape the binding hands back. Cloudflare
 * returns {response} for most chat models and {choices:[{message:{content}}]}
 * for others; a reply read as empty because of the wrapper is not a real answer,
 * so every shape the binding uses is read here.
 */
export function modelText(result: unknown): string {
  if (typeof result === 'string') return result;
  if (!isRecord(result)) return '';
  if (typeof result.response === 'string') return result.response;
  const choices = result.choices;
  if (Array.isArray(choices)) {
    const first = choices[0];
    if (isRecord(first)) {
      const message = first.message;
      if (isRecord(message) && typeof message.content === 'string') return message.content;
      if (typeof first.text === 'string') return first.text;
    }
  }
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

/**
 * Every complete JSON object in a reply, at any depth. A reply cut off at a
 * size or time limit has no closing bracket, so the whole thing will not parse;
 * the items that were finished are still worth keeping, and a draft that covers
 * 24 of 30 rows is more useful to a vendor than an error.
 */
export function salvageObjects(text: string): Record<string, unknown>[] {
  const found: Record<string, unknown>[] = [];
  let depth = 0;
  let start = -1;
  let inString = false;
  let escaped = false;
  for (let i = 0; i < text.length; i += 1) {
    const char = text[i];
    if (inString) {
      if (escaped) escaped = false;
      else if (char === '\\') escaped = true;
      else if (char === '"') inString = false;
      continue;
    }
    if (char === '"') inString = true;
    else if (char === '{') {
      if (depth === 0) start = i;
      depth += 1;
    } else if (char === '}') {
      depth -= 1;
      if (depth === 0 && start !== -1) {
        try {
          const parsed: unknown = JSON.parse(text.slice(start, i + 1));
          if (isRecord(parsed)) found.push(parsed);
        } catch {
          /* a broken fragment is skipped, not fatal */
        }
        start = -1;
      }
    }
  }
  return found;
}

/**
 * The token counts the provider itself reported, or null when it reported none.
 *
 * The gateway bills against these, so they are read and never estimated here: a
 * number invented in this file would be a number a vendor's allowance is charged
 * for. Workers AI answers with `usage.prompt_tokens` / `completion_tokens`; the
 * chat shape nests the same fields, and an OpenAI-shaped reply uses input/output.
 */
export function modelUsage(result: unknown): { input: number; output: number } | null {
  if (!isRecord(result)) return null;
  const raw = isRecord(result.usage) ? result.usage : null;
  if (raw === null) return null;
  const pick = (...keys: string[]): number | null => {
    for (const key of keys) {
      const value = raw[key];
      if (typeof value === 'number' && Number.isFinite(value) && value >= 0) return value;
    }
    return null;
  };
  const input = pick('prompt_tokens', 'input_tokens');
  const output = pick('completion_tokens', 'output_tokens');
  if (input === null || output === null) return null;
  return { input, output };
}

export function modelJson(result: unknown): Record<string, unknown> | null {
  if (isRecord(result) && isRecord(result.response)) return result.response;
  return jsonObjectFrom(modelText(result));
}
