// The plain-language layer for the live board: what is live right now in
// words, which order has waited longest, and one plain line per column saying
// what that stage means. Pure functions, so the wording rules are tested
// without a browser.
import { formatPlural } from '../../../lib/format.ts';
import type { AdminOrderRow, OrderStatusStep } from '../../admin-orders/domain/orders.ts';
import type { BoardLayout, LateByCode } from '../domain/board.ts';

export type Plain = { key: string; vars: Record<string, string | number> };

export type PlainFormat = { count: (value: number) => string };

/** How many live orders sit at each stage, the fullest stage first. */
export function boardCounts(
  layout: BoardLayout,
): { code: string; labelKey: string; count: number }[] {
  const stages = layout.columns.map((column) => ({
    code: column.step.code,
    labelKey: column.step.labelKey,
    count: column.rows.length,
  }));
  if (layout.unplaced.length > 0) {
    stages.push({
      code: 'unplaced',
      labelKey: 'admin.board.otherStatus',
      count: layout.unplaced.length,
    });
  }
  return stages.filter((stage) => stage.count > 0).sort((a, b) => b.count - a.count);
}

/** Every live order on the board, columns and the leftovers together. */
export function boardRows(layout: BoardLayout): AdminOrderRow[] {
  return [...layout.columns.flatMap((column) => column.rows), ...layout.unplaced];
}

/** The live order that has waited longest, or null on an empty board. */
export function longestWaiting(layout: BoardLayout): AdminOrderRow | null {
  const [first, ...rest] = boardRows(layout);
  if (!first) return null;
  return rest.reduce((oldest, row) => (row.placedAt < oldest.placedAt ? row : oldest), first);
}

/**
 * One plain line per column, from the stage's own tone rather than a code. A
 * column holding a card past its limit reads as work even when its stage tone
 * is calm, because the card below it is marked: the line may not say nobody is
 * blocked while the column holds the card to chase. A calm column names its own
 * stage, so "on the way" does not borrow the words for "in progress". A column
 * with no cards gets no line at all: "Nothing here" already says the true
 * thing, and a claim about who is blocked needs cards to be about.
 */
export function columnPlainKey(
  step: OrderStatusStep,
  rowCount: number,
  hasLate?: boolean,
): string | null {
  // an empty column prints no claim at all: "Nothing here" already says the true thing
  if (rowCount === 0) return null;
  // nothing loaded yet: the column makes no claim rather than a wrong one
  if (hasLate === undefined) return null;
  if (step.tone === 'warning' || hasLate) return 'admin.plain.board.column.act';
  if (step.tone === 'error') return 'admin.plain.board.column.problem';
  return 'admin.plain.board.column.moving';
}

/** The same line for the column of statuses the board's steps do not cover. */
export function unplacedPlainKey(rowCount: number, hasLate?: boolean): string | null {
  if (rowCount === 0 || hasLate === undefined) return null;
  return hasLate ? 'admin.plain.board.column.act' : 'admin.plain.board.column.other';
}

/** How many live orders have at least one part past its limit. */
export function boardLateCount(layout: BoardLayout, late: LateByCode): number {
  return boardRows(layout).filter((row) => late.has(row.code)).length;
}

/**
 * The sentence that says how many orders are past their limit, or null when
 * none is: a count of zero drops out of the sentence rather than printing.
 */
export function boardLateLine(
  t: (key: string, vars?: Record<string, string | number>) => string,
  locale: 'ar' | 'en',
  count: number,
): string | null {
  if (count <= 0) return null;
  return formatPlural(count, locale, t, {
    one: 'admin.plain.board.late.one',
    two: 'admin.plain.board.late.two',
    few: 'admin.plain.board.late.few',
    many: 'admin.plain.board.late.many',
  });
}
