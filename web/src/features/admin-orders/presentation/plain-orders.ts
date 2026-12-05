// The plain-language layer for the orders list: what the page holds in words,
// which single order is waiting longest, and one plain line per order saying
// whether it needs the admin at all. Pure functions, so the wording rules are
// tested without a browser.
import { formatPlural } from '../../../lib/format.ts';
import type { Locale } from '../../../i18n/locale-choice.ts';
import type { AdminOrderRow, OrderStatusStep } from '../domain/orders.ts';

export type Plain = { key: string; vars: Record<string, string | number> };

/** One part of an order that has gone past the limit for the step it is on. */
export interface LatePart {
  /** Minutes past the limit as the stuck payload measured them at asOf. */
  overMin: number;
  waitingOn: 'vendor' | 'rider' | 'customer';
  /** When that payload was read, so the minutes can be carried to the live clock. */
  asOf: string;
}

/** What the late line prints: the side it waits on, and the minutes already formatted. */
export interface LateLine {
  over: string;
  /** The same minutes unformatted, so a caller can pick the plural family. */
  minutes: number;
  waitingOn: LatePart['waitingOn'];
}

/**
 * Minutes past the limit right now. The stuck payload is a snapshot, so its
 * figure is carried forward to the same live clock the elapsed line uses: a
 * card left open must not freeze the one number that says how late it is.
 */
export function lateMinutesNow(late: LatePart, now: number): number {
  const elapsed = Math.max(0, (now - new Date(late.asOf).getTime()) / 60_000);
  return late.overMin + elapsed;
}

/** The late line exactly as the card prints it, from the card's own clock. */
export function cardLateLine(late: LatePart, now: number, format: (value: number) => string): LateLine {
  const minutes = lateMinutesNow(late, now);
  return { over: format(minutes), minutes, waitingOn: late.waitingOn };
}

export type PlainFormat = { count: (value: number) => string };

/**
 * The minutes phrase the late line prints. One minute is not "1 minutes", and
 * the family is the one the branch screens already use, so there is a single
 * copy of it in each language rather than one per screen.
 */
export function lateMinutesPhrase(
  minutes: number,
  locale: Locale,
  t: (key: string, vars?: Record<string, string | number>) => string,
): string {
  return formatPlural(Math.round(minutes), locale, t, {
    one: 'branch.minutes.one',
    two: 'branch.minutes.two',
    few: 'branch.minutes.few',
    many: 'branch.minutes.many',
  });
}

/** How many orders on the page sit at each status step, biggest group first. */
export function statusCounts(
  rows: AdminOrderRow[],
  steps: OrderStatusStep[],
): { code: string; labelKey: string; count: number }[] {
  const counted = steps.map((step) => ({
    code: step.code,
    labelKey: step.labelKey,
    count: rows.filter((row) => row.statusCode === step.code).length,
  }));
  // a row whose status is not one of the seeded steps still renders on the page,
  // so the lead has to account for it too rather than undercount the list
  const known = new Set(steps.map((step) => step.code));
  const other = rows.filter((row) => !known.has(row.statusCode)).length;
  if (other > 0) {
    counted.push({ code: 'unplaced', labelKey: 'admin.board.otherStatus', count: other });
  }
  return counted.filter((row) => row.count > 0).sort((a, b) => b.count - a.count);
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
  asOf: string,
): Map<string, LatePart> {
  const worst = new Map<string, LatePart>();
  for (const row of rows) {
    const current = worst.get(row.orderCode);
    if (!current || row.stuckOverMin > current.overMin) {
      worst.set(row.orderCode, { overMin: row.stuckOverMin, waitingOn: row.waitingOn, asOf });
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
  late?: LateLine,
): Plain {
  const plain = (key: string, vars: Plain['vars'] = {}): Plain => ({ key, vars });
  if (row.needsConfirmationCall) return plain('admin.plain.orders.line.needsYou');
  if (step?.isFinal) {
    return plain(
      step.tone === 'success' ? 'admin.plain.orders.line.done' : 'admin.plain.orders.line.stopped',
    );
  }
  if (step?.tone === 'warning') return plain('admin.plain.orders.line.needsYou');
  // A part on Marketak riders with nobody assigned is not moving: the rider is
  // the one thing missing, and dispatch exists for exactly this. The server says
  // which orders have one (0102), so a ready part inside an order that is still
  // cooking is not hidden behind the order's own status. A server that predates
  // the field says nothing, and then the card answers the old way rather than
  // dropping the line.
  const waitingForRider = row.waitingForRider ?? (
    row.fulfilment === 'delivery' && row.deliveryMode === 'platform_riders' && row.statusCode === 'ready'
  );
  if (waitingForRider) return plain('admin.plain.orders.line.needsRider');
  if (row.rider) return plain('admin.plain.orders.line.withRider');
  // Past the limit for its step, so it is not "moving": say how far and on whom.
  if (late) return plain(`admin.plain.orders.line.late.${late.waitingOn}`, { over: late.over });
  return plain('admin.plain.orders.line.moving');
}
