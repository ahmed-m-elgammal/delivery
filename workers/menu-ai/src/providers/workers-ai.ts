// Workers AI adapter: Cloudflare's own models through the AI binding.
// Text model for translation, the llama vision model for extraction.
// Free allowance: 10,000 neurons a day, resets 00:00 UTC, hard stop after that,
// which is exactly why the router can fall through to another provider.

import { EXTRACT_PROMPT, LIMITS, PROVIDERS, translatePrompt } from '../config.ts';
import { modelJson, modelText, type Env } from '../http.ts';
import { ProviderError, type ExtractInput, type Provider, type ProviderReply, type TranslateInput } from '../types.ts';

const NAME = 'workers-ai';
const MODELS = PROVIDERS[NAME];

/** Vision models take the image as a plain array of bytes. */
function toBytes(bytes: Uint8Array): number[] {
  const out = new Array<number>(bytes.length);
  for (let i = 0; i < bytes.length; i += 1) out[i] = bytes[i] as number;
  return out;
}

/** Cloudflare says which kind of failure this is in the message; keep it usable. */
function failure(error: unknown): ProviderError {
  const message = String(error instanceof Error ? error.message : error);
  const lower = message.toLowerCase();
  if (lower.includes('quota') || lower.includes('neuron') || lower.includes('allocation')) {
    return new ProviderError(NAME, 'quota', message.slice(0, 300));
  }
  if (lower.includes('rate') || lower.includes('429')) {
    return new ProviderError(NAME, 'rate_limit', message.slice(0, 300));
  }
  return new ProviderError(NAME, 'error', message.slice(0, 300));
}

export const workersAi: Provider = {
  name: NAME,

  configured(env: Env): boolean {
    return typeof env.AI?.run === 'function';
  },

  async translate(input: TranslateInput, env: Env): Promise<ProviderReply> {
    let result: unknown;
    try {
      result = await env.AI.run(MODELS.translate_model, {
        messages: [
          { role: 'system', content: translatePrompt(input.target) },
          { role: 'user', content: input.text },
        ],
        max_tokens: LIMITS.max_tokens_translate,
        temperature: 0,
      });
    } catch (error) {
      throw failure(error);
    }
    const text = modelText(result)
      .replace(/^\s*```[a-z]*|```\s*$/g, '')
      .replace(/^["'«»]+|["'«»]+$/g, '')
      .trim();
    if (text === '') throw new ProviderError(NAME, 'bad_output', 'empty translation');
    return { provider: NAME, model: MODELS.translate_model, text };
  },

  async extractMenu(input: ExtractInput, env: Env): Promise<ProviderReply> {
    let result: unknown;
    try {
      result = await env.AI.run(MODELS.extract_model, {
        image: toBytes(input.image.bytes),
        prompt: EXTRACT_PROMPT,
        max_tokens: LIMITS.max_tokens_extract,
        temperature: 0,
      });
    } catch (error) {
      throw failure(error);
    }
    const json = modelJson(result);
    if (json === null) throw new ProviderError(NAME, 'bad_output', modelText(result).slice(0, 200));
    return { provider: NAME, model: MODELS.extract_model, json };
  },
};
