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

/** Cloudflare Workers AI vision model, used for photo extraction.
 * Needs a one-time licence acceptance per account (README.md, "Deploy"). */
export const EXTRACT_MODEL = '@cf/meta/llama-3.2-11b-vision-instruct';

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
 * The extraction prompt for one pass over the photo. The image is the whole page
 * every time; only the slice of printed lines changes, so the vendor still takes
 * one photo and the worker does the splitting.
 */
export function chunkPrompt(index: number, total: number): string {
  if (total < 2) return EXTRACT_PROMPT;
  const from = Math.round((index / total) * 100);
  const to = Math.round(((index + 1) / total) * 100);
  const band = total === 2 ? (index === 0 ? 'the top half' : 'the bottom half') : `part ${index + 1} of ${total}`;
  return `${EXTRACT_PROMPT}

THIS PASS: you transcribe only ${band} of this page. This replaces rule 13.
The page is divided into ${total} equal bands of printed lines, top to bottom. Your band runs from about ${from}% down to about ${to}% of the height of the photo.
Start at the first printed line inside your band. Stop at the last printed line inside your band. Do not include a line from another band, even when it starts a new section.
Keep the printed order inside your band. Someone else reads the rest of the page, so a line outside your band is not yours to write.`;
}

/**
 * Extraction prompt. The model transcribes, it never decides: no item, price,
 * size or description that is not printed may appear. Everything unreadable
 * comes back null with confidence 0, and the code flags it for a human.
 */
export const EXTRACT_PROMPT = `You transcribe one photo of a printed restaurant menu into JSON.
The menu may be Arabic, English or both. You are a copier, not a writer.

Absolute rules:
1. Output one JSON object and nothing else. No markdown fences, no sentence before it, no notes.
2. Write Arabic letters as Arabic letters (بانية). Never escape them as \u0643\u0631 style codes: escapes multiply the output six times and the reply gets cut off.
3. Never invent an item, price, size, category or description. If the photo does not show it, it is not in your output.
4. Copy printed text as printed. Do not correct spelling and do not translate: when the page prints only Arabic, name_en stays "". When the page prints both languages, use the printed text for each.
5. Prices: copy the printed price into price_text, digits only, keeping a printed decimal point ("70", "45.5", "١٠٠"). Drop the currency word (جنيه, ج.م, L.E., EGP, £). Never compute, round, convert or repeat a neighbouring price. No price printed means price_text is null.
6. Cannot read a price, a name or a size: set it to null (or "") and set that field's confidence to 0. Never fill a gap with a guess.
7. Sizes of one item (S/M/L, صغير/وسط/كبير, 250 g) are sizes of that item, not separate items. An item with one price has price_text and an empty sizes list.
8. Each printed section heading is a category. An item belongs to the section it is printed under.
9. description is only what the menu prints under or beside the item. When nothing is printed, leave the description keys out of the item entirely.
10. confidence is your own 0 to 1 estimate per field: 1 means the pixels are clear, 0.5 means partly readable, 0 means you are guessing.
11. Each price sits on the same printed line as its item name, beside the dotted leader. Read the name and the price that share a line, and only that pair. Never carry a price up or down a line, and if two items look like they share a price, check the page again before writing it twice.
12. A whole line you cannot read goes in unreadable with a reason, not in items.
13. Copy the whole page, top to bottom, through the very last printed line. Do not stop at the end of a section, a column or a page fold. Before you finish, look at the bottom of the photo and make sure the last line on it is the last item in your output.

JSON shape, exactly these keys:
{"categories":[{"ar":"...","en":"..."}],
 "items":[{"category_ar":"...","category_en":"...",
           "name_ar":"...","name_en":"...",
           "description_ar":"...","description_en":"...",
           "price_text":"70",
           "sizes":[{"label_ar":"وسط","label_en":"Medium","price_text":"90","confidence":0.9}],
           "confidence":{"name":0.95,"description":0.9,"price":0.9,"category":0.95}}],
 "unreadable":[{"text":"...","reason":"price cut off"}]}

Example of one correct item line (Arabic menu, English not printed):
{"category_ar":"المشروبات","category_en":"","name_ar":"كانز بيبسي","name_en":"","description_ar":"","description_en":"","price_text":"15","sizes":[],"confidence":{"name":0.97,"description":1,"price":0.95,"category":0.9}}`;
