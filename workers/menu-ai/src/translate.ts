// POST /translate: menu text in one language, the other one back.
// One call per menu line. The app calls its own backend, the backend calls this.

import { LIMITS, TEXT_MODEL, translatePrompt } from './config.ts';
import { fail, json, modelText, readJson, type Env } from './http.ts';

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

  let result: unknown;
  try {
    result = await env.AI.run(TEXT_MODEL, {
      messages: [
        { role: 'system', content: translatePrompt(to) },
        { role: 'user', content: source },
      ],
      max_tokens: LIMITS.max_tokens_translate,
      temperature: 0,
    });
  } catch (error) {
    return fail('model_failed', 502, { detail: String(error).slice(0, 300) });
  }

  const translation = modelText(result)
    .replace(/^\s*```[a-z]*|```\s*$/g, '')
    .replace(/^["'«»]+|["'«»]+$/g, '')
    .trim();
  if (translation === '') return fail('model_returned_nothing', 502);

  return json({ from, to, source, translation, model: TEXT_MODEL });
}
