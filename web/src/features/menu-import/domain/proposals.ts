// Turns checked import items into approval-queue rows (item_edits). A vendor
// cannot write live items: each imported item is queued as a pending proposal
// and goes live when an admin approves it (rules-v1 13.1). Nothing here talks
// to the network; the repository sends what this builds.
import type { ImportProduct } from './importRows.ts';

/** A name typed in one language, keyed the way the database stores it. */
export type LocalizedText = { ar?: string; en?: string };

/** What an item_edits.proposed holds for a new item; the approve function reads exactly this. */
export interface ProposedItem {
  name: LocalizedText;
  category: LocalizedText;
  is_available: boolean;
  photo_ref: string | null;
  variants: Array<{
    /** Null for a plain item: its one default variant has no size label. */
    label: LocalizedText | null;
    /** Integer piasters, never pounds. */
    price: number;
    is_available: boolean;
  }>;
  /** Sold by the kilo (rules-v1 section 10). Absent on a plain item, which is
   *  what keeps a plain proposal exactly the shape it always was. */
  sold_by_weight?: boolean;
  /** Integer piasters for one kilo; required by 0373 when the flag is true. */
  price_per_kg?: number;
  /** The amounts the shop sells it in, in grams, in the shop's order. */
  weight_options?: Array<{ grams: number }>;
}

const ARABIC_LETTER = /[\u0600-\u06FF]/;

/** One typed label goes under "ar" when it has Arabic letters, otherwise "en". */
export function localize(text: string): LocalizedText {
  const value = text.trim();
  if (value === '') return {};
  return ARABIC_LETTER.test(value) ? { ar: value } : { en: value };
}

/** Letters people read as the same one but type differently: أ إ آ ا, ة ه, ى ي, ؤ و, ئ ي. */
const ARABIC_VARIANTS: Record<string, string> = {
  '\u0623': '\u0627',
  '\u0625': '\u0627',
  '\u0622': '\u0627',
  '\u0671': '\u0627',
  '\u0629': '\u0647',
  '\u0649': '\u064A',
  '\u0624': '\u0648',
  '\u0626': '\u064A',
};
const ARABIC_VARIANT_RE = /[\u0623\u0625\u0622\u0671\u0629\u0649\u0624\u0626]/g;
/** Tashkeel, Quranic marks and tatweel: typed decoration, not part of the name. */
const ARABIC_MARKS_RE = /[\u064B-\u065F\u0670\u06D6-\u06ED\u0640]/g;

/**
 * One comparison form for a typed label. Case, spacing, Arabic letter variants
 * and decoration all fold, so "أ" and "ا" or "ة" and "ه" are the same item to
 * the double-submit guard instead of queueing the sheet twice.
 */
function normalize(text: string): string {
  return text
    .replace(ARABIC_MARKS_RE, '')
    .replace(ARABIC_VARIANT_RE, (letter) => ARABIC_VARIANTS[letter] ?? letter)
    .trim()
    .replace(/\s+/g, ' ')
    .toLowerCase();
}

function texts(value: LocalizedText | null | undefined): string[] {
  return [value?.ar, value?.en].filter((part): part is string => !!part).map(normalize);
}

/** Every name+category pair an item answers to, used to spot an item that is already queued or live. */
export function itemKeys(name: LocalizedText, category: LocalizedText): string[] {
  const keys: string[] = [];
  for (const n of texts(name)) for (const c of texts(category)) keys.push(`${n}|${c}`);
  return keys;
}

export function buildProposal(product: ImportProduct): ProposedItem {
  const name: LocalizedText = {};
  if (product.nameAr.trim() !== '') name.ar = product.nameAr.trim();
  if (product.nameEn.trim() !== '') name.en = product.nameEn.trim();
  return {
    name,
    category: localize(product.category),
    is_available: product.variants.some((variant) => variant.available),
    photo_ref: product.photoRef,
    variants: product.variants.map((variant) => ({
      label: variant.size.trim() === '' ? null : localize(variant.size),
      price: variant.pricePiasters,
      is_available: variant.available,
    })),
    // a weighed item's three keys travel together, and only when the item is
    // weighed: an approval that received them for a plain item would refuse it
    ...(product.soldByWeight
      ? {
          sold_by_weight: true,
          price_per_kg: product.pricePerKgPiasters ?? 0,
          weight_options: (product.weightGrams ?? []).map((grams) => ({ grams })),
        }
      : {}),
  };
}

export interface SubmissionPlan {
  toSend: ProposedItem[];
  /** Items left out because the same name and category is already queued or live. */
  alreadyThere: number;
}

/**
 * Double-submit guard: an item whose name and category match a pending
 * proposal or a live item is left out, so pressing confirm twice or importing
 * the same sheet again adds nothing. Items inside one sheet count too.
 */
export function planSubmission(products: ImportProduct[], existingKeys: Iterable<string>): SubmissionPlan {
  const seen = new Set(existingKeys);
  const toSend: ProposedItem[] = [];
  let alreadyThere = 0;
  for (const product of products) {
    const proposal = buildProposal(product);
    const keys = itemKeys(proposal.name, proposal.category);
    if (keys.some((key) => seen.has(key))) {
      alreadyThere += 1;
      continue;
    }
    for (const key of keys) seen.add(key);
    toSend.push(proposal);
  }
  return { toSend, alreadyThere };
}
