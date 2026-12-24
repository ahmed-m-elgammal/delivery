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

export type MenuPageCounts = {
  shown: number;
  soldOut: number;
  /**
   * True when a catalog holds more rows than were read. The count is then exact
   * (it comes from the server's per-catalog totals) but how many of those rows
   * are sold out is not known, so the line says the count and stops there.
   */
  truncated?: boolean;
};

/** What the grid holds, and how much of it is sold out. */
export function menuLead(counts: MenuPageCounts, f: PlainFormat): Plain {
  if (counts.shown === 0) {
    return { key: 'vendor.plain.menu.leadEmpty', vars: {} };
  }
  if (counts.truncated) {
    return { key: 'vendor.plain.menu.leadCount', vars: { shown: f.countNoun(counts.shown, 'item') } };
  }
  if (counts.soldOut === 0) {
    return { key: 'vendor.plain.menu.leadAllOn', vars: { shown: f.countNoun(counts.shown, 'item') } };
  }
  return {
    key: 'vendor.plain.menu.lead',
    vars: { shown: f.countNoun(counts.shown, 'item'), soldOut: f.countNoun(counts.soldOut, 'item') },
  };
}
