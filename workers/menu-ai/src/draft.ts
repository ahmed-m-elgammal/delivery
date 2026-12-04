// Turns the model's flat transcription into the draft shape the import queue
// already understands, and decides what a human has to look at. The model only
// copies; every number here comes from prices.ts and every flag from a rule in
// this file, so a confident-sounding guess still lands as "needs review".
//
// The item shape matches web/src/features/menu-import/domain/proposals.ts
// (ProposedItem): name and category as {ar,en}, variants with integer piasters.
//
// Two different things are kept apart on purpose:
//   review.*          doubt about a printed value (low confidence, unreadable)
//   needs_translation the menu prints one language only, so the other is empty
// A missing English name is a task for the vendor, not a misreading, and mixing
// the two would bury the real doubts under thirty "translate me" rows.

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
  /** Languages the menu does not print, so the vendor has to supply them. */
  needs_translation: Array<'ar' | 'en'>;
  needs_review: boolean;
}

export interface Draft {
  /** True when the model stopped early and only finished items are here. */
  partial?: boolean;
  categories: Lang[];
  items: DraftItem[];
  unreadable: Array<{ text: string; reason: string }>;
  counts: { categories: number; items: number; flagged: number; needs_translation: number; unreadable: number };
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

  const needsTranslation: Array<'ar' | 'en'> = [];
  if (name.ar === undefined) needsTranslation.push('ar');
  if (name.en === undefined) needsTranslation.push('en');

  const review = {
    name: confidence(scores.name) < LIMITS.confidence_floor,
    description: confidence(scores.description) < LIMITS.confidence_floor,
    category: confidence(scores.category) < LIMITS.confidence_floor,
    price: variants.some((v) => v.needs_review) || confidence(scores.price) < LIMITS.confidence_floor,
  };

  return {
    category,
    name,
    description,
    is_available: true,
    photo_ref: null,
    variants,
    confidence: {
      name: confidence(scores.name),
      description: confidence(scores.description),
      category: confidence(scores.category),
      price: confidence(scores.price),
    },
    review,
    needs_translation: needsTranslation,
    needs_review: review.name || review.description || review.category || review.price,
  };
}

/** The draft for one photo. Nothing here is published or written anywhere. */
export function buildDraft(raw: Record<string, unknown>): Draft {
  const warnings: string[] = [];
  const categories: Lang[] = [];
  const addCategory = (value: Lang): void => {
    if (value.ar === undefined && value.en === undefined) return;
    if (categories.some((c) => c.ar === value.ar && c.en === value.en)) return;
    categories.push(value);
  };

  for (const entry of list(raw.categories)) {
    addCategory(isRecord(entry) ? lang(entry.ar, entry.en) : {});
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
    // the model sometimes keeps one heading for every section: trust the items too
    addCategory(item.category);
    items.push(item);
  }
  if (items.length > LIMITS.max_items) {
    warnings.push(`only the first ${LIMITS.max_items} items are kept, the photo has more`);
    items.length = LIMITS.max_items;
  }
  if (categories.length > LIMITS.max_categories) {
    warnings.push(`only the first ${LIMITS.max_categories} categories are kept`);
    categories.length = LIMITS.max_categories;
  }

  for (const entry of list(raw.unreadable)) {
    const value = isRecord(entry) ? entry : {};
    unreadable.push({ text: text(value.text), reason: text(value.reason) || 'unreadable' });
  }

  const flagged = items.filter((item) => item.needs_review).length;
  const needsTranslation = items.filter((item) => item.needs_translation.length > 0).length;
  if (flagged > 0) warnings.push(`${flagged} of ${items.length} items have a value to check before they are queued`);
  if (needsTranslation > 0) {
    warnings.push(`${needsTranslation} items print one language only: the other language has to be filled before going live`);
  }

  return {
    categories,
    items,
    unreadable,
    counts: {
      categories: categories.length,
      items: items.length,
      flagged,
      needs_translation: needsTranslation,
      unreadable: unreadable.length,
    },
    warnings,
  };
}
