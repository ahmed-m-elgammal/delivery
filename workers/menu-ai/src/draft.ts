// Turns the model's flat transcription into the draft shape the import queue
// already understands, and decides what a human has to look at. The model only
// copies; every number here comes from prices.ts and every flag from a rule in
// this file, so a confident-sounding guess still lands as "needs review".
//
// The item shape matches web/src/features/menu-import/domain/proposals.ts
// (ProposedItem): name and category as {ar,en}, variants with integer piasters.

import { LIMITS } from './config.ts';
import { priceToPiasters } from './prices.ts';
import { isRecord } from './http.ts';

export type Lang = { ar?: string; en?: string };

export interface DraftVariant {
  label: Lang | null;
  /** Integer piasters, or null when no readable price was printed. */
  price: number | null;
  /** Exactly what the model copied, so a human can see the printed text. */
  price_text: string | null;
  needs_review: boolean;
}

export interface DraftItem {
  category: Lang;
  name: Lang;
  description: Lang;
  is_available: boolean;
  photo_ref: null;
  variants: DraftVariant[];
  confidence: { name: number; description: number; category: number; price: number };
  review: { name: boolean; description: boolean; category: boolean; price: boolean };
  needs_review: boolean;
}

export interface Draft {
  categories: Lang[];
  items: DraftItem[];
  unreadable: Array<{ text: string; reason: string }>;
  counts: { categories: number; items: number; flagged: number; unreadable: number };
  warnings: string[];
}

const text = (value: unknown): string => (typeof value === 'string' ? value.trim() : '');

const list = (value: unknown): unknown[] => (Array.isArray(value) ? value : []);

/** Confidence as 0 to 1; a missing or silly value counts as 0 (unread). */
function confidence(value: unknown): number {
  const number = typeof value === 'number' ? value : Number(value);
  if (!Number.isFinite(number)) return 0;
  return Math.min(1, Math.max(0, number));
}

function lang(ar: unknown, en: unknown): Lang {
  const out: Lang = {};
  const arabic = text(ar);
  const english = text(en);
  if (arabic !== '') out.ar = arabic;
  if (english !== '') out.en = english;
  return out;
}

function langOrNull(ar: unknown, en: unknown): Lang | null {
  const value = lang(ar, en);
  return value.ar === undefined && value.en === undefined ? null : value;
}

function variant(raw: unknown, fallbackConfidence: number): DraftVariant {
  const entry = isRecord(raw) ? raw : {};
  const printed = text(entry.price_text);
  const price = priceToPiasters(printed);
  const score = entry.confidence === undefined ? fallbackConfidence : confidence(entry.confidence);
  return {
    label: langOrNull(entry.label_ar, entry.label_en),
    price,
    price_text: printed === '' ? null : printed,
    // a price the parser cannot read is flagged even if the model was sure
    needs_review: price === null || score < LIMITS.confidence_floor,
  };
}

function buildItem(raw: unknown): DraftItem | null {
  const entry = isRecord(raw) ? raw : {};
  const name = lang(entry.name_ar, entry.name_en);
  if (name.ar === undefined && name.en === undefined) return null;

  const scores = isRecord(entry.confidence) ? entry.confidence : {};
  const category = lang(entry.category_ar, entry.category_en);
  const description = lang(entry.description_ar, entry.description_en);

  const sizes = list(entry.sizes);
  const variants = sizes.length
    ? sizes.map((size) => variant(size, confidence(scores.price)))
    : [variant({ price_text: entry.price_text }, confidence(scores.price))];

  const nameScore = confidence(scores.name);
  const priceScore = confidence(scores.price);

  const review = {
    name: nameScore < LIMITS.confidence_floor || name.ar === undefined || name.en === undefined,
    description: confidence(scores.description) < LIMITS.confidence_floor,
    category: confidence(scores.category) < LIMITS.confidence_floor,
    price: variants.some((v) => v.needs_review) || priceScore < LIMITS.confidence_floor,
  };

  return {
    category,
    name,
    description,
    is_available: true,
    photo_ref: null,
    variants,
    confidence: {
      name: nameScore,
      description: confidence(scores.description),
      category: confidence(scores.category),
      price: priceScore,
    },
    review,
    needs_review: review.name || review.description || review.category || review.price,
  };
}

/** The draft for one photo. Nothing here is published or written anywhere. */
export function buildDraft(raw: Record<string, unknown>): Draft {
  const warnings: string[] = [];

  const categories: Lang[] = [];
  for (const entry of list(raw.categories)) {
    const value = isRecord(entry) ? lang(entry.ar, entry.en) : {};
    const duplicate = categories.some((c) => c.ar === value.ar && c.en === value.en);
    if (!duplicate && (value.ar !== undefined || value.en !== undefined)) categories.push(value);
  }
  if (categories.length > LIMITS.max_categories) {
    warnings.push(`only the first ${LIMITS.max_categories} categories are kept`);
    categories.length = LIMITS.max_categories;
  }

  const items: DraftItem[] = [];
  const unreadable: Draft['unreadable'] = [];
  for (const entry of list(raw.items)) {
    const item = buildItem(entry);
    if (item === null) {
      const source = isRecord(entry) ? entry : {};
      unreadable.push({
        text: text(source.name_ar) || text(source.name_en) || text(source.text),
        reason: 'name not readable',
      });
      continue;
    }
    items.push(item);
  }
  if (items.length > LIMITS.max_items) {
    warnings.push(`only the first ${LIMITS.max_items} items are kept, the photo has more`);
    items.length = LIMITS.max_items;
  }

  for (const entry of list(raw.unreadable)) {
    const value = isRecord(entry) ? entry : {};
    unreadable.push({ text: text(value.text), reason: text(value.reason) || 'unreadable' });
  }

  const flagged = items.filter((item) => item.needs_review).length;
  if (flagged > 0) warnings.push(`${flagged} of ${items.length} items need a human before they are queued`);

  return {
    categories,
    items,
    unreadable,
    counts: { categories: categories.length, items: items.length, flagged, unreadable: unreadable.length },
    warnings,
  };
}
