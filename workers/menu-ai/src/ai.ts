// The only file that talks to a model provider. Both capabilities call in here,
// so swapping the provider later is this file plus config.ts, and the endpoints
// never change.
//
// Today: Cloudflare Workers AI through the AI binding. Free allowance is 10,000
// neurons a day, reset at 00:00 UTC, and it stops hard when it is gone; a spent
// allowance is reported as `quota` so the caller can say so plainly.

import { EXTRACT_MODEL, EXTRACT_PROMPT, LIMITS, PROVIDER, TRANSLATE_MODEL, translatePrompt } from './config.ts';
import { jsonObjectFrom, modelJson, modelText, type Env } from './http.ts';

export interface AiReply {
  provider: string;
  model: string;
  /** The translation, for translate. */
  text?: string;
  /** The model's own JSON transcription, for extractMenu. Never the final draft. */
  json?: Record<string, unknown>;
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

/** Vision models take the image as a plain array of bytes. */
function toBytes(bytes: Uint8Array): number[] {
  const out = new Array<number>(bytes.length);
  for (let i = 0; i < bytes.length; i += 1) out[i] = bytes[i] as number;
  return out;
}

export async function translateText(text: string, target: 'ar' | 'en', env: Env): Promise<AiReply> {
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
  if (translation === '') throw new AiFailure('bad_output', 'empty translation');
  return { provider: PROVIDER, model: TRANSLATE_MODEL, text: translation };
}

export async function extractMenu(input: ExtractInput, env: Env): Promise<AiReply> {
  if (input.kind === 'object') {
    // The R2 binding is not in wrangler.toml yet: menu photos live in Supabase
    // Storage today, and R2 is where they move next (README.md, "Inputs").
    throw new AiFailure('not_enabled', `object input is not enabled yet: ${input.key}`);
  }

  let result: unknown;
  try {
    result = await env.AI.run(EXTRACT_MODEL, {
      image: toBytes(input.bytes),
      prompt: EXTRACT_PROMPT,
      max_tokens: LIMITS.max_tokens_extract,
      temperature: 0,
    });
  } catch (error) {
    throw failure(error);
  }
  const raw = modelText(result);
  const json = modelJson(result);
  if (json === null) {
    // A reply that stops mid-object means the page was too much for one answer.
    // Say so plainly: the caller splits the photo and sends each half.
    const cut = !raw.trimEnd().endsWith('}');
    throw new AiFailure(
      cut ? 'truncated' : 'bad_output',
      cut
        ? 'the model stopped before the end of the menu: send the photo as two halves and check the second'
        : raw.slice(0, 200),
    );
  }
  return { provider: PROVIDER, model: EXTRACT_MODEL, json };
}
