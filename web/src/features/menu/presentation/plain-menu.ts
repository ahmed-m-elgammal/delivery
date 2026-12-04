// The plain-language layer for the vendor's menu: one sentence about what is
// on the page, and one line per item saying whether a customer can order it.
// Pure functions, so the wording rules are tested without a browser.
export type Plain = { key: string; vars: Record<string, string | number> };

export type PlainFormat = { count: (value: number) => string };

export type MenuPageCounts = { shown: number; soldOut: number };

/** What this page of the menu holds, and how much of it is sold out. */
export function menuLead(counts: MenuPageCounts, f: PlainFormat): Plain {
  if (counts.shown === 0) {
    return { key: 'vendor.plain.menu.leadEmpty', vars: {} };
  }
  if (counts.soldOut === 0) {
    return { key: 'vendor.plain.menu.leadAllOn', vars: { shown: f.count(counts.shown) } };
  }
  return {
    key: 'vendor.plain.menu.lead',
    vars: { shown: f.count(counts.shown), soldOut: f.count(counts.soldOut) },
  };
}

/** One plain line under an item: can a customer order it right now. */
export function itemPlainKey(available: boolean): string {
  return available ? 'vendor.plain.menu.line.on' : 'vendor.plain.menu.line.off';
}
