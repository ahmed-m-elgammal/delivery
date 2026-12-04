// POST /translate: menu text in one language, the other one back.
// One call per menu line. The app calls its own backend, the backend calls this.
// The answer always names the provider that produced it.

import { LIMITS } from './config.ts';
import { fail, json, readJson, type Env } from './http.ts';
import { NoProviderAnswered, providerStatus, translateWithFallback } from './providers/index.ts';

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
    const { reply, attempts } = await translateWithFallback({ text: source, target: to }, env);
    return json({
      from,
      to,
      source,
      translation: reply.text ?? '',
      provider: reply.provider,
      model: reply.model,
      attempts,
    });
  } catch (error) {
    if (error instanceof NoProviderAnswered) {
      return fail('no_provider_answered', 502, { attempts: error.attempts, providers: providerStatus(env) });
    }
    throw error;
  }
}
