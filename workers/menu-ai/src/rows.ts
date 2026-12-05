// The model's reply, turned into something the worker can work with.
//
// The model answers in short rows (config.ts, EXTRACT_PROMPT): a section row, a
// column-header row, an item row with one price cell per printed column, and "?"
// when it is unsure. Everything here is about turning that into items, and about
// keeping the items a cut reply did finish.
//
// Nothing here decides what is true: a row is dropped only when it carries no
// name, and a printed price is never changed, only carried, dropped or handed
// to a person with a reason (see doubtPrice and checkSectionPrices).

import { priceToPiasters } from './prices.ts';

export interface RawRowItem extends Record<string, unknown> {
  category_ar?: string;
  category_en?: string;
  name_ar?: string;
  name_en?: string;
  description_ar?: string;
  description_en?: string;
  price_text?: string | null;
  sizes?: Array<{ label_ar: string; label_en: string; price_text: string | null; confidence: number }>;
}

const entries = (value: unknown): Record<string, unknown>[] =>
  Array.isArray(value) ? value.filter((entry): entry is Record<string, unknown> => typeof entry === 'object' && entry !== null) : [];

/**
 * The model writes short rows (config.ts, EXTRACT_PROMPT). They become the item
 * objects the rest of the worker already works with: a section row sets the
 * category of every row under it, a column row says what the price cells mean,
 * and a "?" marks a row the model is unsure of, which is a low confidence rather
 * than a separate idea.
 */
export function rowCount(raw: Record<string, unknown>): number {
  return Array.isArray(raw.rows) ? raw.rows.length : entries(raw.items).length;
}

/**
 * A printed ingredient list under an item, not an item: "صوص - بطاطس - جبن",
 * or the long dash-joined line a boxed meal prints under its name. Two or more
 * dashes is the test, because a dish name with one dash ("شاورما - ساندوتش") is
 * still a dish.
 *
 * The prompt forbids these as rows (config.ts, rule 12) and the model writes
 * them anyway: on the two real OPA photos 23 of 65 rows were these lines, with
 * and without a price beside them, and a stronger rule 12 changed which ones but
 * not how many. So the decision is made here, where it holds.
 */
function ingredientLine(name: string): boolean {
  const parts = name
    .split(/[-–—]/)
    .map((part) => part.trim())
    .filter((part) => part !== '');
  if (parts.length < 3) return false;
  // A price range (٢٠٠-٣٠٠-٤٠٠) or a size list is not an ingredient list: at
  // least two of the parts have to be words. A dish name with one hyphen
  // (شاورما - ساندوتش) never reaches here, because it has two parts.
  return parts.filter((part) => /\p{L}/u.test(part)).length >= 2;
}


type Scores = Record<string, number>;

/**
 * Hand an item's price to a person. The price stays as read (or is emptied by
 * the caller) and the confidence drops under the review floor, so the review
 * screen tags the row; the reason says why, in the vendor's own terms.
 */
function doubtPrice(item: Record<string, unknown>, reason: string): void {
  const scores = (item.confidence ?? {}) as Scores;
  scores.price = Math.min(typeof scores.price === 'number' ? scores.price : 0, 0.3);
  item.confidence = scores;
  if (typeof item.review_reason !== 'string') item.review_reason = reason;
}

const hasSizes = (item: Record<string, unknown>): boolean => Array.isArray(item.sizes);

/** A readable price: "170" yes; "", null, and a printed "-" no. */
const readablePrice = (item: Record<string, unknown>): boolean => priceToPiasters(item.price_text) !== null;

/** No price text at all. A printed dash is text, so it is not empty: it is a blank the menu itself prints. */
const noPriceText = (item: Record<string, unknown>): boolean =>
  typeof item.price_text !== 'string' || item.price_text.trim() === '';

/**
 * Prices float beside the line between a dish and its ingredients, and the model
 * reads that column by order, so one dish's price lands on its neighbour. On the
 * real OPA page 1 the meals column printed 160, 160, 200, 160, 160, 170 against
 * six dishes and came back 160, 160, 160, 160, 170 and an empty row: the 170
 * sat on وجبه فاهيتا, which printed 160.
 *
 * A structural test, no model and no knowledge of any dish: in a section, the
 * priced row directly above a row with no price text is the likeliest to have
 * taken the price of the row below it, so it is tagged with that reason. It is
 * tagged and not emptied. The worker cannot tell a slid price from a right one
 * (on page 1 the kids' meal printed 100 and 90, 100 was read right and 90 was
 * dropped, and the same rule fires on it), and blanking a right price costs the
 * vendor a retype on every import where the model drops one. A tagged value is
 * looked at, an emptied one is retyped. Only the one row above is touched: a
 * flag on half the menu is a flag nobody reads.
 *
 * Rows with sizes are not touched: their price cells are read by column. What
 * this cannot see: a wrong price in a section where every row has one (page 1
 * prints بول شيدر at 25 and the model reads 20), and a price that slid without
 * leaving an empty row behind. The OPA gate in test/photo-report.mjs is what
 * sees those, against the printed prices.
 */
function checkSectionPrices(items: Record<string, unknown>[]): void {
  const key = (item: Record<string, unknown> | undefined): string => `${String(item?.category_ar ?? '')}|${String(item?.category_en ?? '')}`;
  items.forEach((item, index) => {
    const below = items[index + 1];
    if (below === undefined || hasSizes(item) || hasSizes(below)) return;
    if (key(item) !== key(below)) return;
    if (readablePrice(item) && noPriceText(below)) {
      doubtPrice(item, `a price of ${String(item.price_text).trim()} was read here and may belong to the row below, which has none`);
    }
  });
}
export function rowsToItems(raw: Record<string, unknown>): Record<string, unknown>[] {
  const rows = Array.isArray(raw.rows) ? raw.rows : null;
  if (rows === null) return entries(raw.items);

  const items: Record<string, unknown>[] = [];
  const headings = new Set<string>();
  let category = { ar: '', en: '' };
  let columns: string[] = [];

  for (const row of rows) {
    if (!Array.isArray(row)) continue;
    const kind = typeof row[0] === 'string' ? row[0].trim() : '';
    const ar = typeof row[1] === 'string' ? row[1].trim() : '';
    const en = typeof row[2] === 'string' ? row[2].trim() : '';

    if (kind === '##') {
      category = { ar, en };
      columns = [];
      if (ar !== '') headings.add(ar);
      if (en !== '') headings.add(en);
      continue;
    }
    if (kind === '~') {
      // A printed row of price columns: 150 جرام / 250 جرام and the like.
      columns = row
        .slice(1)
        .filter((cell): cell is string => typeof cell === 'string')
        .map((cell) => cell.trim());
      continue;
    }
    const cells = row
      .slice(3)
      .filter((cell): cell is string => typeof cell === 'string' && cell.trim() !== '?')
      .map((cell) => cell.trim());
    const doubt = row.some((cell) => typeof cell === 'string' && cell.trim() === '?');
    const priced = cells.filter((cell) => cell !== '');

    // The line belongs to the item printed above it, so it becomes that item's
    // description and never a row of its own. A run of them all lands on the
    // nearest real item, because an ingredient line is never itself an item.
    //
    // The item's own printed price is the one that wins: the price beside an
    // ingredient line is not moved onto the item and not summed into it. On the
    // real pages that price is the item's own read a second time, or a
    // neighbouring dish's price (page 1 reads وجبه فاهيتا at 170, which is
    // مكرونه فوتوتشيني's printed 170 one row below it). The line's price is
    // discarded, but when it disagrees with the item's own the item is tagged
    // for a person (below): that flag was dropped once as noise and is back,
    // because the count behind "noise" was made by matching names and missed
    // وجبه اوبا, whose 200 sat on its ingredient line while the item kept 160.
    if (ingredientLine(ar !== '' ? ar : en)) {
      const above = items[items.length - 1];
      if (above === undefined) {
        // A page that opens on an ingredient line has nothing to attach it to.
        // It is kept as a row a human is asked about, because a dropped row is
        // invisible afterwards and a flagged one is not.
        items.push({
          category_ar: category.ar,
          category_en: category.en,
          name_ar: ar,
          name_en: en,
          price_text: null,
          confidence: { name: 0.3, price: 0, category: 0.9, description: 1 },
        });
      } else {
        if (above.description_ar === undefined && above.description_en === undefined) {
          if (ar !== '') above.description_ar = ar;
          if (en !== '') above.description_en = en;
        }
        // The price beside an ingredient line is thrown away, but when it
        // disagrees with the item's own, one of the two sits on the wrong
        // dish and the row has to be looked at. It is never moved or summed.
        const linePrice = priced[0];
        if (linePrice !== undefined && !hasSizes(above) && priceToPiasters(linePrice) !== priceToPiasters(above.price_text)) {
          doubtPrice(above, `an ingredient line under this dish carried ${linePrice}, not ${String(above.price_text ?? 'nothing')}: one of the two is on the wrong dish`);
        }
      }
      continue;
    }

    // One item row, one price cell per printed column: those become the sizes of
    // the item, which is exactly what the import queue calls a variant.
    if (columns.length > 1 && cells.length > 1) {
      items.push({
        category_ar: category.ar,
        category_en: category.en,
        name_ar: ar,
        name_en: en,
        price_text: null,
        sizes: cells.map((cell, index) => ({
          label_ar: columns[index] ?? '',
          label_en: '',
          price_text: cell === '' ? null : cell,
          confidence: cell === '' ? 0 : doubt ? 0.3 : 0.9,
        })),
        confidence: { name: doubt ? 0.3 : 0.9, price: doubt ? 0.3 : 0.9, category: 0.9, description: 1 },
      });
      continue;
    }

    items.push({
      category_ar: category.ar,
      category_en: category.en,
      name_ar: ar,
      name_en: en,
      price_text: priced[0] ?? null,
      // A row carries no description, so that field is certain (1) rather than
      // missing: a missing score reads as 0 and would flag every row.
      confidence: { name: doubt ? 0.3 : 0.9, price: doubt || priced[0] === undefined ? 0 : 0.95, category: 0.9, description: 1 },
    });
  }

  // A heading written as an item (no price, and the name is one of the model's
  // own headings) is a heading: it would otherwise reach the draft as an item.
  const kept = items.filter((item) => {
    const hasPrice = item.price_text !== null || Array.isArray(item.sizes);
    if (hasPrice) return true;
    const itemAr = typeof item.name_ar === 'string' ? item.name_ar.trim() : '';
    const itemEn = typeof item.name_en === 'string' ? item.name_en.trim() : '';
    return !headings.has(itemAr) && !headings.has(itemEn);
  });
  checkSectionPrices(kept);
  return kept;
}

/** Complete ["..."] rows out of a reply that was cut before its closing brace. */
export function salvageRows(raw: string): unknown[][] {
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

/** The name an item is recognised by when two passes both write it. */
export function nameKey(item: Record<string, unknown>): string {
  const ar = typeof item.name_ar === 'string' ? item.name_ar.trim() : '';
  const en = typeof item.name_en === 'string' ? item.name_en.trim() : '';
  return (ar !== '' ? ar : en).replace(/\s+/g, ' ');
}

export const printedPrice = (item: Record<string, unknown>): string | null =>
  typeof item.price_text === 'string' && item.price_text.trim() !== '' ? item.price_text.trim() : null;

/**
 * Two passes can write the same row, and the continuation pass is told not to.
 * When it happens anyway the row is kept once: the copy that has a price wins,
 * because a row read twice usually lost its price in one of the two.
 */
export function mergeChunks(chunks: Record<string, unknown>[][]): Record<string, unknown>[] {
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
      const seenPrice = printedPrice(seen);
      if (seenPrice === null && printedPrice(item) !== null) byName.set(key, item);
      else if (seenPrice !== null && Array.isArray(item.sizes) && !Array.isArray(seen.sizes)) byName.set(key, item);
    }
  }
  return order.map((key) => byName.get(key) as Record<string, unknown>);
}
