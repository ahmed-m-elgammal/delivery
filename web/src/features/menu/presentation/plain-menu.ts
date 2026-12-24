// The plain-language layer for the vendor's menu: one sentence about what the
// grid is showing. Pure functions, so the wording rules are tested without a
// browser. (The per-item line went with the flat list on 24 Dec 2026: a card in
// the grid already says whether a customer can order the item.)
export type Plain = { key: string; vars: Record<string, string | number> };

export type PlainFormat = {
  count: (value: number) => string;
  /** A count with its noun: a bare numeral in front of «صنف» is wrong at 2 and 11. */
  countNoun: (value: number, noun: 'item') => string;
};

export type MenuPageCounts = { shown: number; soldOut: number };

/** What the grid holds, and how much of it is sold out. */
export function menuLead(counts: MenuPageCounts, f: PlainFormat): Plain {
  if (counts.shown === 0) {
    return { key: 'vendor.plain.menu.leadEmpty', vars: {} };
  }
  if (counts.soldOut === 0) {
    return { key: 'vendor.plain.menu.leadAllOn', vars: { shown: f.countNoun(counts.shown, 'item') } };
  }
  return {
    key: 'vendor.plain.menu.lead',
    vars: { shown: f.countNoun(counts.shown, 'item'), soldOut: f.countNoun(counts.soldOut, 'item') },
  };
}
