// The branch menu as the screens use it: categories, items with their sizes
// (variants), and the keyset pages the server sends. Rows come from the menu
// tables through vendor_menu_page (migration 0052); nothing here is a fixture.
import type { Locale } from '@/i18n';

/**
 * Fold Arabic the way menu_search_key does in the database: the alef forms
 * collapse to a bare alef, ة and ه are one letter, ى and ي are one letter, and
 * case is ignored. The board searches the rows it already holds, so it must
 * fold them itself or a bare alef would miss a name written with أ.
 */
export function foldMenuText(text: string): string {
  return text
    .trim()
    .toLowerCase()
    .replace(/[أإآ]/g, 'ا')
    .replace(/ة/g, 'ه')
    .replace(/ى/g, 'ي');
}

export interface MenuCategory {
  id: string;
  nameAr: string;
  nameEn: string;
}

export interface MenuVariant {
  id: string;
  /** Size label; both empty for the one default variant of a plain item. */
  labelAr: string;
  labelEn: string;
  pricePiasters: number;
}

export interface MenuItem {
  id: string;
  categoryId: string | null;
  nameAr: string;
  nameEn: string;
  /** False when the vendor ran out: the item stays on the menu, marked out. */
  available: boolean;
  /** False when the product needs no preparation: an order of it starts at a rider (Q48). */
  needsPreparation: boolean;
  /** A change for this item is waiting for admin approval. */
  pendingEdit: boolean;
  /** The section that waiting change moves the item to, when it is a move (0152). */
  pendingCategoryId?: string | null;
  /**
   * The item's own picture, as the gateway stored it (menus/<vendor>/<file>),
   * or '' when it has none yet. Set by hand from the item (0194), and live only
   * after an admin approves the proposal that carries it.
   */
  imageKey: string;
  /** The picture a waiting proposal would give the item, or '' when none is waiting. */
  pendingPhotoKey: string;
  /** True when the waiting proposal takes the item's picture away. */
  pendingPhotoRemoved: boolean;
  /** Keyset order, with the id as tie-breaker. */
  sortOrder: number;
  variants: MenuVariant[];
  /** True when the shop sells this by the kilo (rules-v1 section 10). Absent
   *  on a row read before 0377, which is a plain item. */
  soldByWeight?: boolean;
  /** Integer piasters for one kilo; null or absent on a plain item. */
  pricePerKgPiasters?: number | null;
  /** The amounts it is sold in, in grams, in the shop's order. */
  weightGrams?: number[];
}

/** Items per page. The server sends one page at a time, never the whole menu. */
export const MENU_PAGE_SIZE = 8;

/** Where the next page starts: the last row of the page before it. */
export interface MenuCursor {
  sort: number;
  id: string;
}

export interface MenuPage {
  items: MenuItem[];
  /** Total items matching the filter, for the "8 of 14" line. */
  total: number;
  /** Rows the page asked for: the board shows the whole menu, the price grid a page at a time. */
  size: number;
  /** One-based page number. */
  page: number;
  pageCount: number;
}

/** A name in the shown language, falling back to the other one when it is empty. */
export function localName(ar: string, en: string, locale: Locale): string {
  const [first, second] = locale === 'ar' ? [ar, en] : [en, ar];
  return first.trim() !== '' ? first : second;
}

export function itemName(item: MenuItem, locale: Locale): string {
  return localName(item.nameAr, item.nameEn, locale);
}

export function variantLabel(variant: MenuVariant, locale: Locale): string {
  return localName(variant.labelAr, variant.labelEn, locale);
}

/** The price a card shows: the lowest size. Zero sizes cannot happen for a live item. */
export function lowestPrice(item: MenuItem): number {
  return item.variants.reduce(
    (low, variant) => Math.min(low, variant.pricePiasters),
    item.variants[0]?.pricePiasters ?? 0,
  );
}

/** A typed price that passed: whole piasters, above zero. */
export type PriceCheck = { ok: true; piasters: number } | { ok: false };

/** Checks price text the vendor typed. Zero is refused: a live size costs something. */
export function checkPrice(text: string, parse: (raw: string) => number | null): PriceCheck {
  const piasters = parse(text);
  return piasters === null || piasters <= 0 ? { ok: false } : { ok: true, piasters };
}

/** Piasters as the text a vendor edits: 4500 gives "45", 4550 gives "45.5", Western digits. */
export function priceInputText(piasters: number): string {
  const pounds = Math.floor(piasters / 100);
  const rest = piasters % 100;
  if (rest === 0) return String(pounds);
  return `${pounds}.${String(rest).padStart(2, '0').replace(/0$/, '')}`;
}

export function hasSizes(item: MenuItem): boolean {
  return item.variants.length > 1;
}

export function cursorAfter(items: MenuItem[]): MenuCursor | null {
  const last = items[items.length - 1];
  return last ? { sort: last.sortOrder, id: last.id } : null;
}

export function pageCountFor(total: number, size: number = MENU_PAGE_SIZE): number {
  return Math.max(1, Math.ceil(total / Math.max(1, size)));
}

type Localized = { ar?: unknown; en?: unknown } | null | undefined;

function text(value: unknown): string {
  return typeof value === 'string' ? value : '';
}

/** One row of vendor_menu_page, as PostgREST returns it. */
export interface MenuRow {
  id: string;
  category_id: string | null;
  name: Localized;
  is_available: boolean;
  needs_preparation: boolean;
  sort_order: number;
  has_pending_edit: boolean;
  pending_category_id?: string | null;
  image_key?: string | null;
  pending_photo_key?: string | null;
  pending_photo_removed?: boolean;
  variants: Array<{ id: string; label: Localized; price: number }> | null;
  sold_by_weight?: boolean | null;
  price_per_kg?: number | string | null;
  weight_options?: Array<{ grams: number }> | null;
}

/**
 * A change to a live item that is not stock. Each is one pending item_edits row
 * that an admin approves (migration 0116): the browser never writes a live row.
 *
 * `details` carries only the parts the vendor actually moved, because the
 * server applies every key it is given: a name replaces the whole name object
 * (a blank language is dropped, not kept), and a variant price replaces that
 * size. `move` carries the section alone, so the admin's queue reads "move"
 * and not a rename to the name the item already has. `archive` stands alone by
 * rule (0116 refuses it beside any other key).
 *
 * A picture is not here: an item's photo goes live at once through
 * set_item_photo (0195), never through this queue, because a picture is not a
 * price. A proposal that carries photo_ref is one an older build queued, and an
 * admin still approves it.
 */
export type ItemEdit =
  | {
      kind: 'details';
      itemId: string;
      /** The new name, or null when the vendor did not touch it. */
      name: { ar: string; en: string } | null;
      /** The preparation switch, or null when this proposal does not touch it. */
      needsPreparation: boolean | null;
      /** Only the sizes whose price the vendor changed. */
      variants: Array<{ id: string; price: number }>;
      /** The weight, when the vendor moved it: false means it is a plain item
       *  again, and null means this proposal does not touch it. */
      soldByWeight?: boolean | null;
      /** The kilo price in piasters, or null when this proposal leaves it. */
      pricePerKg?: number | null;
      /** The amounts in grams, replaced as a set; null leaves them alone. */
      weightGrams?: number[] | null;
    }
  | { kind: 'move'; itemId: string; categoryId: string }
  | { kind: 'archive'; itemId: string };

/** The proposed jsonb for an item edit; names are trimmed and a blank language is left out. */
export function itemEditProposal(edit: ItemEdit): Record<string, unknown> {
  if (edit.kind === 'archive') return { archive: true };
  if (edit.kind === 'move') return { category_id: edit.categoryId };
  const proposed: Record<string, unknown> = {};
  if (edit.name) {
    const name: Record<string, string> = {};
    if (edit.name.ar.trim() !== '') name.ar = edit.name.ar.trim();
    if (edit.name.en.trim() !== '') name.en = edit.name.en.trim();
    proposed.name = name;
  }
  if (edit.needsPreparation !== null) proposed.needs_preparation = edit.needsPreparation;
  if (edit.variants.length > 0) proposed.variants = edit.variants;
  // the three weight keys travel together when the item is weighed (0376), and
  // a switch to plain sends the flag alone, which clears the other two
  if (edit.soldByWeight === false) proposed.sold_by_weight = false;
  else if (edit.soldByWeight === true) {
    proposed.sold_by_weight = true;
    if (edit.pricePerKg !== null && edit.pricePerKg !== undefined) {
      proposed.price_per_kg = edit.pricePerKg;
    }
    if (edit.weightGrams !== null && edit.weightGrams !== undefined) {
      proposed.weight_options = edit.weightGrams.map((grams) => ({ grams }));
    }
  }
  return proposed;
}

/** Whether a details edit can be sent: a name in at least one language. */
export function detailsReady(nameAr: string, nameEn: string): boolean {
  return nameAr.trim() !== '' || nameEn.trim() !== '';
}

export function parseMenuRow(row: MenuRow): MenuItem {
  return {
    id: row.id,
    categoryId: row.category_id,
    nameAr: text(row.name?.ar),
    nameEn: text(row.name?.en),
    available: row.is_available,
    // a row that predates 0118 says nothing, and an item that needs preparing
    // waits for the store: the safe answer is the one that changes no order
    needsPreparation: row.needs_preparation !== false,
    pendingEdit: row.has_pending_edit,
    pendingCategoryId: typeof row.pending_category_id === 'string' ? row.pending_category_id : null,
    imageKey: text(row.image_key),
    pendingPhotoKey: text(row.pending_photo_key),
    pendingPhotoRemoved: row.pending_photo_removed === true,
    sortOrder: row.sort_order,
    // a row from a build before 0377 says nothing about weight, and the safe
    // answer is a plain item: it is what that item was
    soldByWeight: row.sold_by_weight === true,
    pricePerKgPiasters:
      row.price_per_kg === null || row.price_per_kg === undefined
        ? null
        : Number(row.price_per_kg),
    weightGrams: (row.weight_options ?? [])
      .map((option) => Number(option.grams))
      .filter((grams) => Number.isFinite(grams) && grams > 0),
    variants: (row.variants ?? []).map((variant) => ({
      id: variant.id,
      labelAr: text(variant.label?.ar),
      labelEn: text(variant.label?.en),
      pricePiasters: Number(variant.price),
    })),
  };
}
