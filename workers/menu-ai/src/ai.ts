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

import { EXTRACT_INPUT, EXTRACT_MODEL, EXTRACT_PROMPT, LIMITS, PROVIDER, TRANSLATE_MODEL, continuationPrompt, translatePrompt } from './config.ts';
import { modelJson, modelText, modelUsage, salvageObjects, type Env } from './http.ts';
import { mergeChunks, nameKey, printedPrice, rowCount, rowsToItems, salvageRows } from './rows.ts';

export interface ChunkReport {
  chunk: number;
  items: number;
  partial: boolean;
  failed?: string;
  /** What this pass wrote, so a loss can be seen per pass instead of only in the total. */
  read: Array<{ name_ar: string; price_text: string | null }>;
  /** The first part of the reply, so a pass that reads nonsense can be seen. */
  sample?: string;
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
  /** Tokens the provider reported for this call, summed over passes; null if it
   * reported none. The gateway charges a vendor's allowance against this, so a
   * missing count is reported as missing, never as a guess. */
  usage: { input: number; output: number } | null;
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

export type AiFailureKind = 'quota' | 'rate_limit' | 'error' | 'bad_output' | 'truncated' | 'not_enabled' | 'runaway';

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

async function ask<T>(capability: string, attempt: () => Promise<T>, tries: number = LIMITS.model_attempts): Promise<{ value: T; attempts: number }> {
  let last: AiFailure = new AiFailure('error', 'no attempt was made');
  for (let n = 1; n <= tries; n += 1) {
    try {
      return { value: await attempt(), attempts: n };
    } catch (error) {
      last = error instanceof AiFailure ? error : failure(error);
      const retry = RETRYABLE.has(last.kind) && n < tries;
      console.log(JSON.stringify({ event: retry ? 'model_retry' : 'model_failed', capability, attempt: n, failure: last.kind }));
      if (!retry) throw last;
    }
  }
  throw last;
}

/** Base64 for a data URL, in chunks so a 2 MB photo does not blow the stack. */
function toBase64(bytes: Uint8Array): string {
  let binary = '';
  const chunk = 0x8000;
  for (let index = 0; index < bytes.length; index += chunk) {
    binary += String.fromCharCode(...bytes.subarray(index, index + chunk));
  }
  return btoa(binary);
}

const mimeOf = (bytes: Uint8Array): string =>
  bytes.length > 3 && bytes[0] === 0x89 && bytes[1] === 0x50 ? 'image/png' : 'image/jpeg';

/** The payload for one extraction call, in the shape the chosen model expects. */
function extractPayload(image: Uint8Array, prompt: string): Record<string, unknown> {
  const common = { max_tokens: LIMITS.max_tokens_extract, temperature: 0 };
  if (EXTRACT_INPUT === 'chat') {
    return {
      ...common,
      messages: [
        {
          role: 'user',
          content: [
            { type: 'text', text: prompt },
            { type: 'image_url', image_url: { url: `data:${mimeOf(image)};base64,${toBase64(image)}` } },
          ],
        },
      ],
    };
  }
  return { ...common, image: toBytes(image), prompt };
}

/** Vision models take the image as a plain array of bytes. */
function toBytes(bytes: Uint8Array): number[] {
  const out = new Array<number>(bytes.length);
  for (let i = 0; i < bytes.length; i += 1) out[i] = bytes[i] as number;
  return out;
}

export async function translateText(text: string, target: 'ar' | 'en', env: Env): Promise<AiReply> {
  let usage: { input: number; output: number } | null = null;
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
    usage = modelUsage(result);
    const translation = modelText(result)
      .replace(/^\s*```[a-z]*|```\s*$/g, '')
      .replace(/^["'«»]+|["'«»]+$/g, '')
      .trim();
    if (translation === '') {
      throw new AiFailure('bad_output', `empty translation; the model sent back: ${JSON.stringify(result).slice(0, 240)}`);
    }
    return translation;
  });
  return { provider: PROVIDER, model: TRANSLATE_MODEL, text: value, attempts, usage };
}

/** One pass over the photo: the items that pass finished, and whether it was cut. */
async function readChunk(
  imageBytes: Uint8Array,
  prompt: string,
  env: Env,
): Promise<{
  value: { items: Record<string, unknown>[]; partial: boolean; unreadable: Record<string, unknown>[]; raw: string };
  attempts: number;
  usage: { input: number; output: number } | null;
}> {
  // One try per pass, not two: the next pass over the same photo is the retry,
  // and asking twice inside a pass is what turned a slow page into 444 seconds.
  const read = await ask('extractMenu', async () => {
    let result: unknown;
    try {
      result = await env.AI.run(EXTRACT_MODEL, extractPayload(imageBytes, prompt));
    } catch (error) {
      throw failure(error);
    }
    const raw = modelText(result);
    const json = modelJson(result);
    const usage = modelUsage(result);
    if (json !== null) {
      // A pass that answers with hundreds of rows is not reading a printed page:
      // it is writing one. Rejecting it is honest; merging it buries the page.
      const rows = rowCount(json);
      if (rows > LIMITS.max_rows_per_pass) {
        throw new AiFailure('runaway', `this pass wrote ${rows} rows for one page, which is not a menu page`);
      }
      const unreadable = Array.isArray(json.unreadable)
        ? json.unreadable.filter((entry): entry is Record<string, unknown> => typeof entry === 'object' && entry !== null)
        : [];
      return { items: rowsToItems(json), partial: false, unreadable, raw, usage };
    }

    // A reply that stops mid-object means this pass had too much to say. The
    // items it finished are real, so they are kept and the draft says so.
    const cut = !raw.trimEnd().endsWith('}');
    if (cut) {
      // The row schema survives a cut better than the object one: every finished
      // row is a complete [...] and the last, unfinished one simply has no
      // closing bracket.
      const rows = salvageRows(raw);
      if (rows.length > 0) {
        return { items: rowsToItems({ rows }), partial: true, unreadable: [], raw, usage };
      }
    }
    const salvaged = cut
      ? salvageObjects(raw).filter((entry) => 'name_ar' in entry || 'name_en' in entry || 'price_text' in entry)
      : [];
    if (salvaged.length > 0) return { items: salvaged, partial: true, unreadable: [], raw, usage };
    throw new AiFailure(
      cut ? 'truncated' : 'bad_output',
      cut ? 'this pass stopped before one whole item was finished' : raw.slice(0, 200),
    );
  }, 1);
  return { value: read.value, attempts: read.attempts, usage: read.value.usage };
}

export async function extractMenu(input: ExtractInput, env: Env): Promise<AiReply> {
  if (input.kind === 'object') {
    // The R2 binding is not in wrangler.toml yet: menu photos live in Supabase
    // Storage today, and R2 is where they move next (README.md, "Inputs").
    throw new AiFailure('not_enabled', `object input is not enabled yet: ${input.key}`);
  }
  const imageBytes = input.bytes;
  const total = Math.max(1, LIMITS.extract_chunks);

  const chunks: ChunkReport[] = [];
  const parts: Record<string, unknown>[][] = [];
  const collected: Record<string, unknown>[] = [];
  const unreadable: Record<string, unknown>[] = [];
  let attempts = 0;
  let lastRaw = '';
  let lastFailure: AiFailure | null = null;
  // Summed over passes: a page read in three strips was three calls and the
  // vendor is charged for all three.
  const usage = { input: 0, output: 0 };
  let usageSeen = false;

  for (let index = 0; index < total; index += 1) {
    // The first pass reads the page. A later pass is only asked for when the
    // pass before it stopped early, and it carries on from the last item that
    // pass wrote, so the model never has to guess where a slice of the page ends.
    const prompt =
      index === 0 ? EXTRACT_PROMPT : continuationPrompt(collected.map((item) => ({ name_ar: nameKey(item), price_text: printedPrice(item) })));
    try {
      const { value, attempts: used, usage: passUsage } = await readChunk(imageBytes, prompt, env);
      attempts += used;
      if (passUsage !== null) {
        usageSeen = true;
        usage.input += passUsage.input;
        usage.output += passUsage.output;
      }
      lastRaw = value.raw;
      parts.push(value.items);
      collected.push(...value.items);
      unreadable.push(...value.unreadable);
      chunks.push({
        chunk: index + 1,
        items: value.items.length,
        partial: value.partial,
        read: value.items.map((item) => ({ name_ar: nameKey(item), price_text: printedPrice(item) })),
        sample: value.raw.slice(0, 300),
      });
      if (!value.partial) break;
    } catch (error) {
      // One pass failing does not throw away the pass before it.
      lastFailure = error instanceof AiFailure ? error : failure(error);
      attempts += 1;
      chunks.push({ chunk: index + 1, items: 0, partial: true, failed: lastFailure.kind, read: [] });
    }
  }

  const items = mergeChunks(parts);
  if (items.length === 0) {
    throw lastFailure ?? new AiFailure('bad_output', `the model returned no rows; it sent back: ${lastRaw.slice(0, 400)}`);
  }
  // The page is only short when the last pass ran and did not finish it.
  const lastChunk = chunks[chunks.length - 1];
  const partial = lastChunk !== undefined && (lastChunk.partial || lastChunk.failed !== undefined);
  return {
    provider: PROVIDER,
    model: EXTRACT_MODEL,
    json: { items, unreadable },
    attempts,
    partial,
    chunks,
    usage: usageSeen ? usage : null,
  };
}
