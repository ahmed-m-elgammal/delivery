// The only file that talks to a model provider. Both capabilities call in here,
// so swapping the provider later is this file plus config.ts, and the endpoints
// never change.
//
// Today: Cloudflare Workers AI through the AI binding. Free allowance is 10,000
// neurons a day, reset at 00:00 UTC, and it stops hard when it is gone; a spent
// allowance is reported as `quota` so the caller can say so plainly.
//
// Two things this file does because the vision model is small and unsteady:
//   - one photo is read in LIMITS.extract_chunks passes over the same image,
//     because thirty rows of Arabic plus English do not fit in one reply (the
//     model stops at about 99 seconds with the JSON still open);
//   - a reply that is empty, unparsable or cut off is asked for once more, and
//     a cut reply still gives up the items it finished.

import { EXTRACT_MODEL, LIMITS, PROVIDER, TRANSLATE_MODEL, chunkPrompt, translatePrompt } from './config.ts';
import { modelJson, modelText, salvageObjects, type Env } from './http.ts';

export interface ChunkReport {
  chunk: number;
  items: number;
  partial: boolean;
  failed?: string;
}

export interface AiReply {
  provider: string;
  model: string;
  /** The translation, for translate. */
  text?: string;
  /** The model's own transcription, merged across chunks, for extractMenu. */
  json?: Record<string, unknown>;
  /** How many model calls it took, retries included. */
  attempts: number;
  /** True when part of the page could not be read in any pass. */
  partial?: boolean;
  /** What each pass over the photo produced. */
  chunks?: ChunkReport[];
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

const entries = (value: unknown): Record<string, unknown>[] =>
  Array.isArray(value) ? value.filter((entry): entry is Record<string, unknown> => typeof entry === 'object' && entry !== null) : [];

export async function translateText(text: string, target: 'ar' | 'en', env: Env): Promise<AiReply> {
  const { value, attempts } = await ask('translate', async () => {
    let result: unknown;
    try {
      // One user message, no system role: not every chat template has a system turn.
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
    if (translation === '') {
      throw new AiFailure('bad_output', `empty translation; the model sent back: ${JSON.stringify(result).slice(0, 240)}`);
    }
    return translation;
  });
  return { provider: PROVIDER, model: TRANSLATE_MODEL, text: value, attempts };
}

/** One pass over the photo: the items that pass finished, and whether it was cut. */
async function readChunk(
  image: number[],
  prompt: string,
  env: Env,
): Promise<{ value: { items: Record<string, unknown>[]; partial: boolean }; attempts: number }> {
  return ask('extractMenu', async () => {
    let result: unknown;
    try {
      result = await env.AI.run(EXTRACT_MODEL, {
        image,
        prompt,
        max_tokens: LIMITS.max_tokens_extract,
        temperature: 0,
      });
    } catch (error) {
      throw failure(error);
    }
    const raw = modelText(result);
    const json = modelJson(result);
    if (json !== null) return { items: entries(json.items), partial: false };

    // A reply that stops mid-object means this pass had too much to say. The
    // items it finished are real, so they are kept and the draft says so.
    const cut = !raw.trimEnd().endsWith('}');
    const salvaged = cut
      ? salvageObjects(raw).filter((entry) => 'name_ar' in entry || 'name_en' in entry || 'price_text' in entry)
      : [];
    if (salvaged.length > 0) return { items: salvaged, partial: true };
    throw new AiFailure(
      cut ? 'truncated' : 'bad_output',
      cut ? 'this pass stopped before one whole item was finished' : raw.slice(0, 200),
    );
  });
}

/** The same item read twice, at a slice boundary, is one item. */
function mergeChunks(chunks: Record<string, unknown>[][]): Record<string, unknown>[] {
  const seen = new Set<string>();
  const merged: Record<string, unknown>[] = [];
  for (const items of chunks) {
    for (const item of items) {
      const key = [item.name_ar, item.name_en, item.price_text, item.category_ar]
        .map((part) => (typeof part === 'string' ? part.trim() : ''))
        .join('|');
      if (key === '|||' || seen.has(key)) continue;
      seen.add(key);
      merged.push(item);
    }
  }
  return merged;
}

export async function extractMenu(input: ExtractInput, env: Env): Promise<AiReply> {
  if (input.kind === 'object') {
    // The R2 binding is not in wrangler.toml yet: menu photos live in Supabase
    // Storage today, and R2 is where they move next (README.md, "Inputs").
    throw new AiFailure('not_enabled', `object input is not enabled yet: ${input.key}`);
  }
  const image = toBytes(input.bytes);
  const total = Math.max(1, LIMITS.extract_chunks);

  const chunks: ChunkReport[] = [];
  const parts: Record<string, unknown>[][] = [];
  let attempts = 0;
  let lastFailure: AiFailure | null = null;

  for (let index = 0; index < total; index += 1) {
    try {
      const { value, attempts: used } = await readChunk(image, chunkPrompt(index, total), env);
      attempts += used;
      parts.push(value.items);
      chunks.push({ chunk: index + 1, items: value.items.length, partial: value.partial });
    } catch (error) {
      // One slice failing does not throw away the slices that worked.
      lastFailure = error instanceof AiFailure ? error : failure(error);
      attempts += LIMITS.model_attempts;
      chunks.push({ chunk: index + 1, items: 0, partial: true, failed: lastFailure.kind });
    }
  }

  const items = mergeChunks(parts);
  if (items.length === 0) {
    throw lastFailure ?? new AiFailure('bad_output', 'the model returned no items');
  }
  const partial = chunks.some((chunk) => chunk.partial);
  return {
    provider: PROVIDER,
    model: EXTRACT_MODEL,
    json: { items },
    attempts,
    partial,
    chunks,
  };
}
