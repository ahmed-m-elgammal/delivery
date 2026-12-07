// The branch menu as the screens use it: categories, items with their sizes
// (variants), and the keyset pages the server sends. Rows come from the menu
// tables through vendor_menu_page (migration 0052); nothing here is a fixture.
import type { Locale } from '@/i18n';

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
  /** A price change for this item is waiting for admin approval. */
  pendingEdit: boolean;
  /** Keyset order, with the id as tie-breaker. */
  sortOrder: number;
  variants: MenuVariant[];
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

export function hasSizes(item: MenuItem): boolean {
  return item.variants.length > 1;
}

export function cursorAfter(items: MenuItem[]): MenuCursor | null {
  const last = items[items.length - 1];
  return last ? { sort: last.sortOrder, id: last.id } : null;
}

export function pageCountFor(total: number): number {
  return Math.max(1, Math.ceil(total / MENU_PAGE_SIZE));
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
  variants: Array<{ id: string; label: Localized; price: number }> | null;
}

/** A new price for some sizes of one live item, in integer piasters. */
export interface PriceEdit {
  itemId: string;
  variants: Array<{ id: string; price: number }>;
}

/**
 * A change to a live item that is not a price: a new name, a new category, or
 * removal from the menu. Like a price, it is queued for admin approval and
 * changes nothing until an admin approves it (migration 0116).
 */
export type ItemEdit =
  | {
      kind: 'details';
      itemId: string;
      nameAr: string;
      nameEn: string;
      categoryId: string | null;
      /** The preparation switch, or null when this proposal does not touch it. */
      needsPreparation: boolean | null;
    }
  | { kind: 'archive'; itemId: string };

/** The proposed jsonb for an item edit; names are trimmed and a blank language is left out. */
export function itemEditProposal(edit: ItemEdit): Record<string, unknown> {
  if (edit.kind === 'archive') return { archive: true };
  const name: Record<string, string> = {};
  if (edit.nameAr.trim() !== '') name.ar = edit.nameAr.trim();
  if (edit.nameEn.trim() !== '') name.en = edit.nameEn.trim();
  return {
    name,
    ...(edit.categoryId ? { category_id: edit.categoryId } : {}),
    ...(edit.needsPreparation === null ? {} : { needs_preparation: edit.needsPreparation }),
  };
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
    sortOrder: row.sort_order,
    variants: (row.variants ?? []).map((variant) => ({
      id: variant.id,
      labelAr: text(variant.label?.ar),
      labelEn: text(variant.label?.en),
      pricePiasters: Number(variant.price),
    })),
  };
}
