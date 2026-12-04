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

import { EXTRACT_MODEL, EXTRACT_PROMPT, LIMITS, PROVIDER, TRANSLATE_MODEL, continuationPrompt, translatePrompt } from './config.ts';
import { modelJson, modelText, salvageObjects, type Env } from './http.ts';

export interface ChunkReport {
  chunk: number;
  items: number;
  partial: boolean;
  failed?: string;
  /** What this pass wrote, so a loss can be seen per pass instead of only in the total. */
  read: Array<{ name_ar: string; price_text: string | null }>;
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

/** Vision models take the image as a plain array of bytes. */
function toBytes(bytes: Uint8Array): number[] {
  const out = new Array<number>(bytes.length);
  for (let i = 0; i < bytes.length; i += 1) out[i] = bytes[i] as number;
  return out;
}

/**
 * The model writes short rows (config.ts, EXTRACT_PROMPT). They become the item
 * objects the rest of the worker already works with: a section row sets the
 * category of every row under it, and a "?" marks a row the model is unsure of,
 * which is a low confidence rather than a separate idea.
 */
function rowsToItems(raw: Record<string, unknown>): Record<string, unknown>[] {
  const rows = Array.isArray(raw.rows) ? raw.rows : null;
  if (rows === null) return entries(raw.items);

  const items: Record<string, unknown>[] = [];
  const headings = new Set<string>();
  let category = { ar: '', en: '' };
  for (const row of rows) {
    if (!Array.isArray(row)) continue;
    const kind = typeof row[0] === 'string' ? row[0].trim() : '';
    const ar = typeof row[1] === 'string' ? row[1].trim() : '';
    const en = typeof row[2] === 'string' ? row[2].trim() : '';
    if (kind === '##') {
      category = { ar, en };
      if (ar !== '') headings.add(ar);
      if (en !== '') headings.add(en);
      continue;
    }
    if (kind !== '' || (ar === '' && en === '')) continue;
    const price = row.length > 3 && typeof row[3] === 'string' ? row[3].trim() : '';
    const doubt = row.some((cell) => typeof cell === 'string' && cell.trim() === '?');
    items.push({
      category_ar: category.ar,
      category_en: category.en,
      name_ar: ar,
      name_en: en,
      price_text: price === '' ? null : price,
      // A row carries no description, so that field is certain (1) rather than
      // missing: a missing score reads as 0 and would flag every row.
      confidence: { name: doubt ? 0.3 : 0.9, price: doubt || price === '' ? 0 : 0.95, category: 0.9, description: 1 },
    });
  }
  // A heading written as an item (no price, and the name is one of the model's
  // own headings) is a heading: it would otherwise reach the draft as an item
  // with no price.
  return items.filter((item) => {
    if (item.price_text !== null) return true;
    const ar = typeof item.name_ar === 'string' ? item.name_ar.trim() : '';
    const en = typeof item.name_en === 'string' ? item.name_en.trim() : '';
    return !headings.has(ar) && !headings.has(en);
  });
}

/** Complete ["..."] rows out of a reply that was cut before its closing brace. */
function salvageRows(raw: string): unknown[][] {
  const rows: unknown[][] = [];
  for (const chunk of raw.match(/\[[^[\]]*\]/g) ?? []) {
    try {
      const parsed: unknown = JSON.parse(chunk);
      if (Array.isArray(parsed)) rows.push(parsed);
    } catch {
      // a row that does not parse is a row that was not finished
    }
  }
  return rows;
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
): Promise<{
  value: { items: Record<string, unknown>[]; partial: boolean; unreadable: Record<string, unknown>[]; raw: string };
  attempts: number;
}> {
  // One try per pass, not two: the next pass over the same photo is the retry,
  // and asking twice inside a pass is what turned a slow page into 444 seconds.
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
    if (json !== null) {
      return { items: rowsToItems(json), partial: false, unreadable: entries(json.unreadable), raw };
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
        return { items: rowsToItems({ rows }), partial: true, unreadable: [], raw };
      }
    }
    const salvaged = cut
      ? salvageObjects(raw).filter((entry) => 'name_ar' in entry || 'name_en' in entry || 'price_text' in entry)
      : [];
    if (salvaged.length > 0) return { items: salvaged, partial: true, unreadable: [], raw };
    throw new AiFailure(
      cut ? 'truncated' : 'bad_output',
      cut ? 'this pass stopped before one whole item was finished' : raw.slice(0, 200),
    );
  }, 1);
}

/** The name an item is recognised by when two passes both write it. */
function nameKey(item: Record<string, unknown>): string {
  const ar = typeof item.name_ar === 'string' ? item.name_ar.trim() : '';
  const en = typeof item.name_en === 'string' ? item.name_en.trim() : '';
  return (ar !== '' ? ar : en).replace(/\s+/g, ' ');
}

const printedPrice = (item: Record<string, unknown>): string | null =>
  typeof item.price_text === 'string' && item.price_text.trim() !== '' ? item.price_text.trim() : null;

/**
 * Two passes can write the same row, and the continuation pass is told not to.
 * When it happens anyway the row is kept once: the copy that has a price wins,
 * because a row read twice usually lost its price in one of the two.
 */
function mergeChunks(chunks: Record<string, unknown>[][]): Record<string, unknown>[] {
  const byName = new Map<string, Record<string, unknown>>();
  const order: string[] = [];
  for (const items of chunks) {
    for (const item of items) {
      const key = nameKey(item);
      if (key === '') continue;
      const seen = byName.get(key);
      if (seen === undefined) {
        byName.set(key, item);
        order.push(key);
        continue;
      }
      if (printedPrice(seen) === null && printedPrice(item) !== null) byName.set(key, item);
    }
  }
  return order.map((key) => byName.get(key) as Record<string, unknown>);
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
  const collected: Record<string, unknown>[] = [];
  const unreadable: Record<string, unknown>[] = [];
  let attempts = 0;
  let lastRaw = '';
  let lastFailure: AiFailure | null = null;

  for (let index = 0; index < total; index += 1) {
    // The first pass reads the page. A later pass is only asked for when the
    // pass before it stopped early, and it carries on from the last item that
    // pass wrote, so the model never has to guess where a slice of the page ends.
    const prompt =
      index === 0 ? EXTRACT_PROMPT : continuationPrompt(collected.map((item) => ({ name_ar: nameKey(item), price_text: printedPrice(item) })));
    try {
      const { value, attempts: used } = await readChunk(image, prompt, env);
      attempts += used;
      lastRaw = value.raw;
      parts.push(value.items);
      collected.push(...value.items);
      unreadable.push(...value.unreadable);
      chunks.push({
        chunk: index + 1,
        items: value.items.length,
        partial: value.partial,
        read: value.items.map((item) => ({ name_ar: nameKey(item), price_text: printedPrice(item) })),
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
  };
}
