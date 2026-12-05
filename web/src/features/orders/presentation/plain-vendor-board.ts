// The plain-language layer for the vendor's live orders board. Vendors are not
// admins: every line here says what to do, in words a shop owner reads once.
// Pure functions, so the wording rules are tested without a browser.
export type Plain = { key: string; vars: Record<string, string | number> };

/** The nouns the banner counts, each with four agreeing forms. */
export type BoardNoun = 'orderToAccept' | 'orderPreparing' | 'orderReady';

export type PlainFormat = {
  count: (value: number) => string;
  /** A count with its noun, agreeing at every plural branch. Without it the
   *  caller gets a bare count, which is what the wording tests want. */
  countNoun?: (value: number, noun: BoardNoun) => string;
};

export type BoardCounts = { toAccept: number; preparing: number; ready: number };

/** What is waiting for the vendor right now, in one sentence. */
export function vendorBoardLead(counts: BoardCounts, f: PlainFormat): Plain {
  if (counts.toAccept + counts.preparing + counts.ready === 0) {
    return { key: 'vendor.plain.board.leadQuiet', vars: {} };
  }
  const noun = f.countNoun ?? ((value: number) => f.count(value));
  return {
    key: 'vendor.plain.board.lead',
    vars: {
      toAccept: noun(counts.toAccept, 'orderToAccept'),
      preparing: noun(counts.preparing, 'orderPreparing'),
      ready: noun(counts.ready, 'orderReady'),
    },
  };
}

/** One plain line under each column heading: what to do with what is in it. */
export function columnPlainKey(status: 'new' | 'preparing' | 'ready' | 'out'): string {
  return `vendor.plain.board.column.${status}`;
}
