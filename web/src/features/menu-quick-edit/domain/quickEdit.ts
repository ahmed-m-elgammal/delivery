// Quick-edit grid logic: what a typed price means, and which rows changed
// since the last save. Pure functions, so they are tested without a screen.
import type { MenuItem } from '../../menu/domain/menu';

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

export interface PendingChanges {
  /** Ids of items whose price differs from the saved one. */
  priceIds: string[];
  /** Ids of items whose in-stock switch differs from the saved one. */
  stockIds: string[];
  /** Items with any change (an item with both counts once). */
  total: number;
}

export function pendingChanges(saved: MenuItem[], edited: MenuItem[]): PendingChanges {
  const byId = new Map(saved.map((item) => [item.id, item]));
  const priceIds: string[] = [];
  const stockIds: string[] = [];
  const any = new Set<string>();
  for (const item of edited) {
    const before = byId.get(item.id);
    if (!before) continue;
    if (before.pricePiasters !== item.pricePiasters) {
      priceIds.push(item.id);
      any.add(item.id);
    }
    if (before.available !== item.available) {
      stockIds.push(item.id);
      any.add(item.id);
    }
  }
  return { priceIds, stockIds, total: any.size };
}
