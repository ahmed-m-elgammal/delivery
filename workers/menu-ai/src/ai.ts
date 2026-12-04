// The only file that talks to a model provider. Both capabilities call in here,
// so swapping the provider later is this file plus config.ts, and the endpoints
// never change.
//
// Today: Cloudflare Workers AI through the AI binding. Free allowance is 10,000
// neurons a day, reset at 00:00 UTC, and it stops hard when it is gone; a spent
// allowance is reported as `quota` so the caller can say so plainly.
//
// A small vision model is not steady: the same photo came back as 30 items, as
// 11 items and as a reply cut off mid-object on three runs. So a reply that is
// empty, unparsable or cut off is asked for once more (LIMITS.model_attempts)
// before the caller hears about it. Real refusals - quota, auth - are never
// retried, because asking again cannot help.

import { EXTRACT_MODEL, EXTRACT_PROMPT, LIMITS, PROVIDER, TRANSLATE_MODEL, translatePrompt } from './config.ts';
import { modelJson, modelText, salvageObjects, type Env } from './http.ts';

export interface AiReply {
  provider: string;
  model: string;
  /** The translation, for translate. */
  text?: string;
  /** The model's own JSON transcription, for extractMenu. Never the final draft. */
  json?: Record<string, unknown>;
  /** How many times the model was asked before it answered. */
  attempts: number;
  /** True when the reply was cut off and only the finished items were kept. */
  partial?: boolean;
}

/**
 * What extractMenu can be handed: the uploaded image itself, or a reference to
 * an object in storage. Only `bytes` is wired today; `object` is the seam for
 * R2 (README.md, "Inputs"). A key that arrives now is refused out loud.
 */
export type ExtractInput =
  | { kind: 'bytes'; bytes: Uint8Array; mimeType: string }
  | { kind: 'object'; key: string };

export type AiFailureKind = 'quota' | 'rate_limit' | 'error' | 'bad_output' | 'truncated' | 'not_enabled';

export class AiFailure extends Error {
  constructor(
    readonly kind: AiFailureKind,
    message: string,
  ) {
    super(message);
    this.name = 'AiFailure';
  }
}

/** Asking again can fix a bad or cut-off reply; it cannot fix a spent allowance. */
const RETRYABLE: ReadonlySet<AiFailureKind> = new Set(['bad_output', 'truncated', 'rate_limit', 'error']);

/** Cloudflare says which kind of failure this is in the message; keep it usable. */
function failure(error: unknown): AiFailure {
  const message = String(error instanceof Error ? error.message : error);
  const lower = message.toLowerCase();
  if (lower.includes('quota') || lower.includes('neuron') || lower.includes('allocation')) {
    return new AiFailure('quota', message.slice(0, 300));
  }
  if (lower.includes('rate') || lower.includes('429')) {
    return new AiFailure('rate_limit', message.slice(0, 300));
  }
  return new AiFailure('error', message.slice(0, 300));
}

async function ask<T>(capability: string, attempt: () => Promise<T>): Promise<{ value: T; attempts: number }> {
  let last: AiFailure = new AiFailure('error', 'no attempt was made');
  for (let n = 1; n <= LIMITS.model_attempts; n += 1) {
    try {
      return { value: await attempt(), attempts: n };
    } catch (error) {
      last = error instanceof AiFailure ? error : failure(error);
      const retry = RETRYABLE.has(last.kind) && n < LIMITS.model_attempts;
      console.log(JSON.stringify({ event: retry ? 'model_retry' : 'model_failed', capability, attempt: n, failure: last.kind }));
      if (!retry) throw last;
    }
  }
  throw last;
}

/** Vision models take the image as a plain array of bytes. */
function toBytes(bytes: Uint8Array): number[] {
  const out = new Array<number>(bytes.length);
  for (let i = 0; i < bytes.length; i += 1) out[i] = bytes[i] as number;
  return out;
}

export async function translateText(text: string, target: 'ar' | 'en', env: Env): Promise<AiReply> {
  const { value, attempts } = await ask('translate', async () => {
    let result: unknown;
    try {
      // One user message, no system role: Gemma's chat template has no system
      // turn, and a system message there comes back as an empty answer.
      result = await env.AI.run(TRANSLATE_MODEL, {
        messages: [{ role: 'user', content: `${translatePrompt(target)}\n\nText:\n${text}` }],
        max_tokens: LIMITS.max_tokens_translate,
        temperature: 0,
      });
    } catch (error) {
      throw failure(error);
    }
    const translation = modelText(result)
      .replace(/^\s*```[a-z]*|```\s*$/g, '')
      .replace(/^["'«»]+|["'«»]+$/g, '')
      .trim();
    if (translation === '') throw new AiFailure('bad_output', `empty translation; the model sent back: ${JSON.stringify(result).slice(0, 240)}`);
    return translation;
  });
  return { provider: PROVIDER, model: TRANSLATE_MODEL, text: value, attempts };
}

export async function extractMenu(input: ExtractInput, env: Env): Promise<AiReply> {
  if (input.kind === 'object') {
    // The R2 binding is not in wrangler.toml yet: menu photos live in Supabase
    // Storage today, and R2 is where they move next (README.md, "Inputs").
    throw new AiFailure('not_enabled', `object input is not enabled yet: ${input.key}`);
  }
  const image = toBytes(input.bytes);

  const { value, attempts } = await ask('extractMenu', async () => {
    let result: unknown;
    try {
      result = await env.AI.run(EXTRACT_MODEL, {
        image,
        prompt: EXTRACT_PROMPT,
        max_tokens: LIMITS.max_tokens_extract,
        temperature: 0,
      });
    } catch (error) {
      throw failure(error);
    }
    const raw = modelText(result);
    const json = modelJson(result);
    if (json !== null) return { json };

    // A reply that stops mid-object means the page was too much for one answer.
    // Keep every item that was finished: a partial draft beats a hard failure.
    const cut = !raw.trimEnd().endsWith('}');
    const salvaged = cut ? salvageObjects(raw).filter((entry) => 'name_ar' in entry || 'price_text' in entry) : [];
    if (salvaged.length > 0) return { json: { items: salvaged }, partial: true };
    throw new AiFailure(
      cut ? 'truncated' : 'bad_output',
      cut
        ? 'the model stopped before the end of the menu and no item was complete: send the photo as two halves'
        : raw.slice(0, 200),
    );
  });

  return { provider: PROVIDER, model: EXTRACT_MODEL, json: value.json, attempts, partial: value.partial === true };
}
