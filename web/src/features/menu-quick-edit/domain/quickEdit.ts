// Quick-edit grid logic: what a typed price means, and which rows changed
// since the last save. Pure functions, so they are tested without a screen.
import type { MenuItem, PriceEdit } from '../../menu/domain/menu';

export type PriceCheck = { ok: true; piasters: number } | { ok: false };

/**
 * Reads a typed price. The parser comes from the caller (the import feature
 * owns the money-typing rules: Arabic digits, decimal comma), so the two
 * screens accept exactly the same typing. A price must be above zero.
 */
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

/** What the vendor changed on screen and has not saved yet. */
export interface EditOverlay {
  /** New price in piasters, by size (variant) id. */
  prices: Record<string, number>;
  /** New in-stock value, by item id. */
  stock: Record<string, boolean>;
}

export const NO_EDITS: EditOverlay = { prices: {}, stock: {} };

export interface PendingChanges {
  /** Ids of items with a price that differs from the saved one. */
  priceIds: string[];
  /** Ids of items whose in-stock switch differs from the saved one. */
  stockIds: string[];
  /** Items with any change (an item with both counts once). */
  total: number;
}

function changedVariants(item: MenuItem, overlay: EditOverlay) {
  return item.variants.filter((variant) => {
    const next = overlay.prices[variant.id];
    return next !== undefined && next !== variant.pricePiasters;
  });
}

export function pendingChanges(saved: MenuItem[], overlay: EditOverlay): PendingChanges {
  const priceIds: string[] = [];
  const stockIds: string[] = [];
  const any = new Set<string>();
  for (const item of saved) {
    if (changedVariants(item, overlay).length > 0) {
      priceIds.push(item.id);
      any.add(item.id);
    }
    const stock = overlay.stock[item.id];
    if (stock !== undefined && stock !== item.available) {
      stockIds.push(item.id);
      any.add(item.id);
    }
  }
  return { priceIds, stockIds, total: any.size };
}

/** The item as the grid shows it: the saved row with the unsaved edits laid over it. */
export function withEdits(item: MenuItem, overlay: EditOverlay): MenuItem {
  return {
    ...item,
    available: overlay.stock[item.id] ?? item.available,
    variants: item.variants.map((variant) => ({
      ...variant,
      pricePiasters: overlay.prices[variant.id] ?? variant.pricePiasters,
    })),
  };
}

/** The approval-queue rows for the changed prices: one per item, only its changed sizes. */
export function priceEdits(saved: MenuItem[], overlay: EditOverlay): PriceEdit[] {
  const edits: PriceEdit[] = [];
  for (const item of saved) {
    if (item.pendingEdit) continue;
    const changed = changedVariants(item, overlay);
    if (changed.length > 0) {
      edits.push({
        itemId: item.id,
        variants: changed.map((variant) => ({ id: variant.id, price: overlay.prices[variant.id] })),
      });
    }
  }
  return edits;
}
