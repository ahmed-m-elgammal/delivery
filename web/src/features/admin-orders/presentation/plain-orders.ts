// The plain-language layer for the orders list: what the page holds in words,
// which single order is waiting longest, and one plain line per order saying
// whether it needs the admin at all. Pure functions, so the wording rules are
// tested without a browser.
import type { AdminOrderRow, OrderStatusStep } from '../domain/orders.ts';

export type Plain = { key: string; vars: Record<string, string | number> };

export type PlainFormat = { count: (value: number) => string };

/** How many orders on the page sit at each status step, biggest group first. */
export function statusCounts(
  rows: AdminOrderRow[],
  steps: OrderStatusStep[],
): { code: string; labelKey: string; count: number }[] {
  return steps
    .map((step) => ({
      code: step.code,
      labelKey: step.labelKey,
      count: rows.filter((row) => row.statusCode === step.code).length,
    }))
    .filter((row) => row.count > 0)
    .sort((a, b) => b.count - a.count);
}

/** The open order that has been waiting the longest, or null when none is open. */
export function oldestOpen(rows: AdminOrderRow[], steps: OrderStatusStep[]): AdminOrderRow | null {
  const finalCodes = new Set(steps.filter((step) => step.isFinal).map((step) => step.code));
  const open = rows.filter((row) => !finalCodes.has(row.statusCode));
  const [first] = open;
  if (!first) return null;
  return open.reduce((oldest, row) => (row.placedAt < oldest.placedAt ? row : oldest), first);
}

/**
 * One plain line per order: does it need the admin, is it moving, or is it
 * finished. A finished order needs nothing, so it never reads as work.
 */
export function orderPlainKey(row: AdminOrderRow, step: OrderStatusStep | undefined): string {
  if (row.needsConfirmationCall) return 'admin.plain.orders.line.needsYou';
  if (step?.isFinal) {
    return step.tone === 'success'
      ? 'admin.plain.orders.line.done'
      : 'admin.plain.orders.line.stopped';
  }
  if (step?.tone === 'warning') return 'admin.plain.orders.line.needsYou';
  if (row.rider) return 'admin.plain.orders.line.withRider';
  // A ready delivery part on Marketak riders with no rider is not moving: the
  // rider is the one thing missing, and dispatch exists for exactly this.
  if (row.fulfilment === 'delivery' && row.deliveryMode === 'platform_riders' && row.statusCode === 'ready') {
    return 'admin.plain.orders.line.needsRider';
  }
  return 'admin.plain.orders.line.moving';
}
