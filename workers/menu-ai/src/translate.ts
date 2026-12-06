// POST /translate: menu text in one language, the other one back.
// One call per menu line. The app calls its own backend, the backend calls this.

import { AiFailure, translateText } from './ai.ts';
import { LIMITS } from './config.ts';
import { fail, json, readJson, type Env } from './http.ts';

const ARABIC = /[\u0600-\u06FF]/;

/** The language of a menu line: Arabic letters anywhere mean Arabic. */
export function detectLanguage(value: string): 'ar' | 'en' {
  return ARABIC.test(value) ? 'ar' : 'en';
}

export async function translate(request: Request, env: Env): Promise<Response> {
  const body = await readJson(request);
  if (body === null) return fail('json_body_required', 400);

  const source = typeof body.text === 'string' ? body.text.trim() : '';
  if (source === '') return fail('text_required', 400);
  if (source.length > LIMITS.translate_chars) {
    return fail('text_too_long', 413, { limit_chars: LIMITS.translate_chars, chars: source.length });
  }

  const from = detectLanguage(source);
  const asked = body.to;
  if (asked !== undefined && asked !== 'ar' && asked !== 'en') {
    return fail('to_must_be_ar_or_en', 400);
  }
  // "to" can only name the other language: translating Arabic to Arabic is not a job
  const to = asked === undefined || asked === from ? (from === 'ar' ? 'en' : 'ar') : asked;

  try {
    const reply = await translateText(source, to, env);
    return json({ from, to, source, translation: reply.text ?? '', provider: reply.provider, model: reply.model, attempts: reply.attempts, usage: reply.usage });
  } catch (error) {
    if (error instanceof AiFailure) return fail(error.kind, statusFor(error.kind), { detail: error.message });
    throw error;
  }
}

/** One place for how a model failure reads to a caller. */
export function statusFor(kind: AiFailure['kind']): number {
  if (kind === 'quota') return 503;
  if (kind === 'rate_limit') return 429;
  if (kind === 'not_enabled') return 501;
  return 502;
}
