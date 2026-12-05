// The plain-language layer for the orders list: what the page holds in words,
// which single order is waiting longest, and one plain line per order saying
// whether it needs the admin at all. Pure functions, so the wording rules are
// tested without a browser.
import type { AdminOrderRow, OrderStatusStep } from '../domain/orders.ts';

export type Plain = { key: string; vars: Record<string, string | number> };

/** One part of an order that has gone past the limit for the step it is on. */
export interface LatePart {
  overMin: number;
  waitingOn: 'vendor' | 'rider' | 'customer';
}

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
 * The worst late part per order code, built from the stuck screen's own rows.
 * One rule for both screens: the list may not answer "nobody is stuck on it"
 * about an order the stuck screen is showing as past its limit.
 */
export function lateByCode(
  rows: readonly { orderCode: string; stuckOverMin: number; waitingOn: LatePart['waitingOn'] }[],
): Map<string, LatePart> {
  const worst = new Map<string, LatePart>();
  for (const row of rows) {
    const current = worst.get(row.orderCode);
    if (!current || row.stuckOverMin > current.overMin) {
      worst.set(row.orderCode, { overMin: row.stuckOverMin, waitingOn: row.waitingOn });
    }
  }
  return worst;
}

/**
 * One plain line per order: does it need the admin, is it moving, or is it
 * finished. A finished order needs nothing, so it never reads as work.
 */
export function orderPlainKey(
  row: AdminOrderRow,
  step: OrderStatusStep | undefined,
  late?: LatePart,
): Plain {
  const plain = (key: string, vars: Plain['vars'] = {}): Plain => ({ key, vars });
  if (row.needsConfirmationCall) return plain('admin.plain.orders.line.needsYou');
  if (step?.isFinal) {
    return plain(
      step.tone === 'success' ? 'admin.plain.orders.line.done' : 'admin.plain.orders.line.stopped',
    );
  }
  if (step?.tone === 'warning') return plain('admin.plain.orders.line.needsYou');
  if (row.rider) return plain('admin.plain.orders.line.withRider');
  // A ready delivery part on Marketak riders with no rider is not moving: the
  // rider is the one thing missing, and dispatch exists for exactly this.
  if (row.fulfilment === 'delivery' && row.deliveryMode === 'platform_riders' && row.statusCode === 'ready') {
    return plain('admin.plain.orders.line.needsRider');
  }
  // Past the limit for its step, so it is not "moving": say how far and on whom.
  if (late) return plain(`admin.plain.orders.line.late.${late.waitingOn}`, { over: late.overMin });
  return plain('admin.plain.orders.line.moving');
}
