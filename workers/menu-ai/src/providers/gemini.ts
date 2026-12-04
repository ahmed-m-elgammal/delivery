// Gemini adapter: Google's Gemini API over plain REST (no SDK, no dependency).
// It ships switched off: with no GEMINI_API_KEY in the worker it reports
// "not configured" and the router skips it. Nothing here is silent about that -
// the response always names the provider that answered and lists the ones that
// did not, and this adapter never picks a different tier on its own.
//
// Google's free tier uses inputs to improve its products, so which tier (and
// whether vendor photos may go to Gemini at all) is Ali's call, made in the key
// he supplies, not a decision this code takes.

import { EXTRACT_PROMPT, LIMITS, PROVIDERS, translatePrompt } from '../config.ts';
import { jsonObjectFrom, type Env } from '../http.ts';
import { ProviderError, type ExtractInput, type Provider, type ProviderReply, type TranslateInput } from '../types.ts';

const NAME = 'gemini';
const CFG = PROVIDERS[NAME];

interface GeminiReply {
  candidates?: Array<{ content?: { parts?: Array<{ text?: string }> } }>;
  promptFeedback?: { blockReason?: string };
}

function kindFor(status: number, message: string): 'quota' | 'rate_limit' | 'auth' | 'error' {
  const lower = message.toLowerCase();
  if (lower.includes('quota') || lower.includes('exceeded')) return 'quota';
  if (status === 429) return 'rate_limit';
  if (status === 401 || status === 403) return 'auth';
  return 'error';
}

async function generate(model: string, parts: unknown[], env: Env, maxTokens: number, json: boolean): Promise<string> {
  const key = env.GEMINI_API_KEY ?? '';
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), CFG.timeout_ms);
  let response: Response;
  let body: string;
  try {
    response = await fetch(`${CFG.base_url}/models/${model}:generateContent`, {
      method: 'POST',
      headers: { 'content-type': 'application/json', 'x-goog-api-key': key },
      body: JSON.stringify({
        contents: [{ role: 'user', parts }],
        // Gemini 4 ignores temperature/top_p/top_k, so none are sent.
        generationConfig: { maxOutputTokens: maxTokens, ...(json ? { responseMimeType: 'application/json' } : {}) },
      }),
      signal: controller.signal,
    });
    body = await response.text();
  } catch (error) {
    const aborted = controller.signal.aborted;
    throw new ProviderError(NAME, aborted ? 'timeout' : 'error', String(error).slice(0, 200));
  } finally {
    clearTimeout(timer);
  }

  if (!response.ok) throw new ProviderError(NAME, kindFor(response.status, body), `http ${response.status} ${body.slice(0, 200)}`);

  let parsed: GeminiReply;
  try {
    parsed = JSON.parse(body) as GeminiReply;
  } catch {
    throw new ProviderError(NAME, 'bad_output', body.slice(0, 200));
  }
  if (parsed.promptFeedback?.blockReason) {
    throw new ProviderError(NAME, 'bad_output', `blocked: ${parsed.promptFeedback.blockReason}`);
  }
  const text = (parsed.candidates?.[0]?.content?.parts ?? [])
    .map((part) => part.text ?? '')
    .join('')
    .trim();
  if (text === '') throw new ProviderError(NAME, 'bad_output', 'empty reply');
  return text;
}

function base64(bytes: Uint8Array): string {
  let binary = '';
  const chunk = 0x8000;
  for (let i = 0; i < bytes.length; i += chunk) {
    binary += String.fromCharCode(...bytes.subarray(i, i + chunk));
  }
  return btoa(binary);
}

export const gemini: Provider = {
  name: NAME,

  configured(env: Env): boolean {
    return typeof env.GEMINI_API_KEY === 'string' && env.GEMINI_API_KEY.trim() !== '';
  },

  async translate(input: TranslateInput, env: Env): Promise<ProviderReply> {
    const text = await generate(
      CFG.translate_model,
      [{ text: `${translatePrompt(input.target)}\n\nText:\n${input.text}` }],
      env,
      LIMITS.max_tokens_translate,
      false,
    );
    const translation = text.replace(/^\s*```[a-z]*|```\s*$/g, '').replace(/^["'«»]+|["'«»]+$/g, '').trim();
    if (translation === '') throw new ProviderError(NAME, 'bad_output', 'empty translation');
    return { provider: NAME, model: CFG.translate_model, text: translation };
  },

  async extractMenu(input: ExtractInput, env: Env): Promise<ProviderReply> {
    if (input.image.bytes.length > CFG.inline_bytes) {
      throw new ProviderError(NAME, 'error', `image is over Google's ${CFG.inline_bytes} byte inline limit`);
    }
    const text = await generate(
      CFG.extract_model,
      [
        { text: EXTRACT_PROMPT },
        { inline_data: { mime_type: input.image.mimeType, data: base64(input.image.bytes) } },
      ],
      env,
      LIMITS.max_tokens_extract,
      true,
    );
    const json = jsonObjectFrom(text);
    if (json === null) throw new ProviderError(NAME, 'bad_output', text.slice(0, 200));
    return { provider: NAME, model: CFG.extract_model, json };
  },
};
