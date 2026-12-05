// One file for everything that changes: the provider's model ids, both prompts,
// and the limits. Swapping the provider later means editing this file and
// src/ai.ts; the endpoints do not change.

/**
 * Cloudflare Workers AI text model, used for menu translation.
 * Was @cf/meta/llama-3.1-8b-instruct until Cloudflare deprecated it on
 * 2026-05-30 (requests now fail with error 5028), which is why the id lives
 * here: the swap was one line.
 * mistral-small-3.1-24b-instruct: zero data retention, $0.351/M input,
 * $0.555/M output, no reasoning pass, so a 400 token budget is spent on the
 * translation rather than on thinking. gemma-4-26b-a4b-it was cheaper but
 * answered empty on one call in four with the same budget.
 */
export const TRANSLATE_MODEL = '@cf/mistralai/mistral-small-3.1-24b-instruct';

/**
 * Cloudflare Workers AI vision model, used for photo extraction.
 *
 * Was @cf/meta/llama-3.2-11b-vision-instruct, which needs a one-time licence
 * acceptance per account and could not read a dense real page: it answered a two
 * page menu with 272 and 409 rows and a 30 row page with two. Mistral Small 3.1
 * is 24B, state of the art at vision, zero data retention, and it is the model
 * translation already uses, so there is no second licence for Ali to accept.
 * @cf/meta/llama-4-scout-17b-16e-instruct is the other candidate (vision, zero
 * data retention, $0.27/$0.85 per M tokens) if this one disappoints.
 */
export const EXTRACT_MODEL = '@cf/mistralai/mistral-small-3.1-24b-instruct';

/**
 * How the photo is handed to the extraction model:
 *   chat   a chat message with the image as a data URL (multimodal chat models:
 *          mistral-small-3.1, llama-4-scout)
 *   image  { image, prompt } (the llama-3.2-vision shape)
 */
export const EXTRACT_INPUT: 'chat' | 'image' = 'chat';

/** Shown in every response, so a caller knows what it is talking to. */
export const PROVIDER = 'workers-ai';

export const LIMITS = {
  /** One menu line or item name per call. A whole menu is one call per item. */
  translate_chars: 600,
  /** The dashboards resize photos to about 150 KB before upload (hosting doc).
   * This is the hard stop: an image over it is rejected before the model is
   * called, with a clear error, not a model failure. */
  image_bytes: 2 * 1024 * 1024,
  max_items: 150,
  max_categories: 30,
  max_tokens_translate: 400,
  /** How many times a model is asked when its reply is empty, unparsable or
   * cut off. Real refusals (quota, auth) are never retried. */
  model_attempts: 2,
  /** One photo is transcribed in this many passes over the same image. Thirty
   * rows of Arabic plus English do not fit in one reply: the model stops at
   * about 99 seconds with the JSON still open. Two passes of about fifteen rows
   * each fit, and the worker merges them, so the vendor still sends one photo. */
  extract_chunks: 2,
  max_tokens_extract: 4096,
  /** A single pass that writes more rows than this is not reading the page, it
   * is inventing: a printed menu page has tens of rows, not hundreds. Such a
   * pass is rejected rather than merged. */
  max_rows_per_pass: 60,
  /** A tall page is cut into this many horizontal strips, each read on its own.
   * One call over a whole dense page is where this model stops reading: it
   * answered a two page menu with 272 and 409 rows and a 30 row menu with two. */
  strips: 3,
  /** Neighbouring strips overlap by this share of a strip's height, so a row on
   * a seam is fully inside at least one of them. */
  strip_overlap: 0.12,
  max_strip_px: 1400,
  /** A field below this confidence is flagged for review, whatever else is true. */
  confidence_floor: 0.7,
} as const;

export const IMAGE_TYPES = ['image/jpeg', 'image/png', 'image/webp'] as const;

/**
 * Translation prompt. The model returns the translation and nothing else: no
 * quotes, no notes, no romanization. Egyptian street-food names keep the form
 * Egyptian menus print in English, so "بانيه" is "pania" and not "breaded cutlet".
 */
export function translatePrompt(target: 'ar' | 'en'): string {
  const language = target === 'ar' ? 'Egyptian Arabic' : 'English';
  return [
    `You translate restaurant menu text into ${language}.`,
    'Rules:',
    '- Return the translation only, on one line. No quotes, no explanation, no romanization.',
    '- It is a menu, so keep it a menu: a dish name stays a dish name, never a description or a recipe.',
    '- Keep numbers, sizes and brand names as they are.',
    '- Do not add, remove or reorder anything. One input, one output.',
    '- Use the English form Egyptian menus print: بانيه pania, سجق sausage, طعمية falafel, شاورما فراخ chicken shawarma.',
    `- If the text is already in ${language}, return it unchanged.`,
    '- If a word cannot be translated, keep that word as printed instead of inventing a meaning.',
  ].join('\n');
}

/**
 * The prompt for a second pass over the same photo. It does not ask for a slice
 * of the page: the model is told where the first pass stopped and to carry on
 * from there. Splitting by band of the page was tried first and lost rows on
 * both sides of the seam (11 items in the top band, 1 in the bottom band of a
 * 30 row menu), because a small vision model cannot see where a band ends.
 * Continuing from the last item it actually wrote has no seam to guess.
 */
export function continuationPrompt(previous: ReadonlyArray<{ name_ar: string; price_text: string | null }>): string {
  const last = previous[previous.length - 1];
  if (last === undefined) return EXTRACT_PROMPT;
  const stop = last.price_text === null ? `"${last.name_ar}"` : `"${last.name_ar}" at ${last.price_text}`;
  const done = previous
    .slice(-3)
    .map((item) => (item.price_text === null ? item.name_ar : `${item.name_ar} ${item.price_text}`))
    .filter((text) => text !== '')
    .join(' / ');
  return `${EXTRACT_PROMPT}

THIS PASS: this page was already transcribed, and that transcription stopped after the line printing ${stop}. This replaces rule 13.
Continue from the printed line immediately after that one, and go on through the very last printed line of the photo.
Do not write again a line that was already transcribed (${done}), and do not skip a line to get past them.
If you cannot find ${stop} on the page, transcribe the whole page from the top instead.`;
}

/**
 * Extraction prompt. The model transcribes, it never decides: no item, price,
 * section or description that is not printed may appear.
 *
 * The reply is a list of short rows, not one JSON object per item. A verbose
 * item object (four confidence numbers, sizes, empty description keys) costs
 * about 250 tokens, so thirty rows ran past the output cap and came back cut in
 * half; a row here costs about ten. The draft the worker returns is unchanged:
 * src/draft.ts expands rows into the shape the import queue already takes.
 */
/**
 * The prompt for one horizontal strip of a tall page. Strips exist because a
 * whole dense page is more than this model reads in one call: it either stops
 * after two rows or writes hundreds of invented ones.
 */
export function stripPrompt(index: number, total: number): string {
  const place = index === 0 ? 'the top' : index === total - 1 ? 'the bottom' : 'the middle';
  return `${EXTRACT_PROMPT}

THIS PHOTO IS A STRIP: it is ${place} strip of ${total} that a taller page was cut into, with a little overlap between neighbours.
- Transcribe every printed row that lies fully inside this strip.
- A row cut by the top edge or the bottom edge is only partly here: leave it out, the neighbouring strip reads it.
- Do not describe the strip, do not say what you are doing, and do not write any sentence before the JSON.`;
}

export const EXTRACT_PROMPT = `You transcribe one photo of a printed restaurant menu into JSON.
The menu may be Arabic, English or both. You are a copier, not a writer.

Absolute rules:
1. Output one JSON object and nothing else. No markdown fences, no sentence before it, no notes.
2. Write Arabic letters as Arabic letters (بانية). Never escape them as \u0643 style codes: escapes multiply the output six times and the reply gets cut off.
3. Never invent an item, price, size, section or description. If the photo does not show it, it is not in your output.
4. Copy printed text as printed. Do not correct spelling and do not translate: a language the page does not print stays "".
5. Prices: copy the printed digits into the price field, keeping a printed decimal point ("70", "45.5", "١٠٠"). Drop the currency word (جنيه, ج.م, L.E., EGP, £). Never compute, round, convert or repeat a neighbouring price.
6. A dash or a dot printed where the price belongs is a printed value: put "-" in that row's price field, exactly that character, and nothing else. Never give that row the price above it or below it, never repeat the previous price into it, and never leave the cell blank when something is printed there.
7. Each price sits on the same printed line as its item name, beside the dotted leader. Read the name and the price that share a line, and only that pair. Never carry a price up or down a line.
8. Sizes of one item (S/M/L, صغير/وسط/كبير, 250 g) are one row with the sizes joined by " / " in the name, not separate rows.
9. Copy the whole page, top to bottom, through the very last printed line. Do not stop at the end of a section, a column or a page fold. Before you finish, look at the bottom of the photo and make sure the last line on it is the last row in your output.
10. A whole line you cannot read goes in unreadable with a reason, not in rows.
11. A printed section heading is never an item row: a line that names a section and has no price of its own is a ["##", ar, en] row.
12. An ingredient list printed under an item (صوص - بطاطس - جبن, or any line of ingredients joined by dashes) is part of the item above it and is never a row of its own. That line prints no price of its own: the price beside it belongs to the item named on the line above. The name of a row is the printed item name (شير بوكس, بوكس اوبا, مكرونه فوتوتشيني), never the ingredient text printed under it. If the name you are about to write contains two or more dashes, or is a list of ingredients, do not write that row at all.
13. If a section prints several price columns (150 جرام and 250 جرام), give each item one price cell per column in that order, "" where the printed cell is blank or dotted, and never repeat the item once per column.

The JSON, exactly these keys:
{"rows":[["##","<section heading ar>","<section heading en>"],
         ["~","<column header 1>","<column header 2>"],
         ["","<item name ar>","<item name en>","<price>"],
         ["","<item name ar>","<item name en>","<price 1>","<price 2>"],
         ["","<item name ar>","<item name en>","<price>","?"]],
 "unreadable":[{"text":"...","reason":"price cut off"}]}

Row rules:
- ["##", ar, en] is a printed section heading. Every item after it belongs to that section until the next heading.
- ["", ar, en, price] is an item. name_ar first, name_en second, the printed price third. When the page prints only Arabic, name_en is "".
- Add "?" as a fifth element only when you are unsure of that row's name or price.
- Printed order, top to bottom. One row per printed item name, nothing else. An ingredient line under an item is not an item, even when a price is printed beside it.

Example of three correct rows:
{"rows":[["##","المشروبات",""],["","كانز بيبسي","","15"],["","سجق","",""]],"unreadable":[]}`;
