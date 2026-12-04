// The plain-language layer for the live board: what is live right now in
// words, which order has waited longest, and one plain line per column saying
// what that stage means. Pure functions, so the wording rules are tested
// without a browser.
import type { AdminOrderRow, OrderStatusStep } from '../../admin-orders/domain/orders.ts';
import type { BoardLayout } from '../domain/board.ts';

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

/** One plain line per column, from the stage's own tone rather than a code. */
export function columnPlainKey(step: OrderStatusStep): string {
  if (step.tone === 'warning') return 'admin.plain.board.column.act';
  if (step.tone === 'error') return 'admin.plain.board.column.problem';
  return 'admin.plain.board.column.moving';
}
