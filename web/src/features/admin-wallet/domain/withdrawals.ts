// A customer asking for his balance back in cash (0284), as the admin list holds
// it.
//
// The customer is told 24 to 48 hours on his own screen. That promise is only
// real if somebody is looking, so the one number this file exists to serve is
// how long he has been waiting, and the one rule is when that is too long.
//
// The server decides everything else: admin_balance_withdrawals returns only the
// requests still waiting (p_open_only defaults to true), oldest first, and the
// three calls behind this screen are admin-only. Nothing here works out who may
// do what.

export interface WithdrawalRequest {
  withdrawalId: string;
  customerName: string | null;
  customerPhone: string | null;
  /** what he asked for, in piasters; null only if the server did not say */
  amountPiasters: number | null;
  /** the wallet number the money goes to */
  destination: string | null;
  method: string | null;
  status: 'requested' | 'sent' | 'cancelled';
  requestedAt: string | null;
  sentAt: string | null;
  /** the server's own count, in hours, to one decimal */
  hoursWaiting: number | null;
  /** the admin who marked it sent, as the server records him: an id */
  sentBy: string | null;
  /** that id turned into a name, filled in by the screen that read the list */
  sentByName?: string | null;
}

/** The promise made to the customer on his own screen: 48 hours. */
export const PROMISE_HOURS = 48;

/** Past the promise. Colour is never the only signal: the row also says "late". */
export function isLate(hours: number | null): boolean {
  return hours !== null && hours >= PROMISE_HOURS;
}

function str(value: unknown): string | null {
  return typeof value === 'string' && value !== '' ? value : null;
}

function num(value: unknown): number | null {
  return typeof value === 'number' && Number.isFinite(value) ? value : null;
}

/**
 * Hours waited: the server's count, or the gap from the moment he asked when
 * the count is missing. A row with neither stays null and reads as unknown -
 * a request hours old must never draw as "just now".
 */
function hoursOf(row: Record<string, unknown>, askedAt: string | null): number | null {
  const given = num(row.hoursWaiting) ?? num(row.hours_waiting);
  if (given !== null) return Math.max(0, given);
  if (askedAt === null) return null;
  const at = Date.parse(askedAt);
  if (Number.isNaN(at)) return null;
  return Math.max(0, (Date.now() - at) / 3_600_000);
}

/**
 * One row of admin_balance_withdrawals.
 *
 * A row without an amount is kept, not dropped: a person waiting for his money
 * is still waiting, and the screen says the amount is missing rather than
 * quietly leaving him out of the list. Only a row with no id at all is dropped,
 * because there is nothing to act on.
 */
export function parseWithdrawal(row: unknown): WithdrawalRequest | null {
  const r = row as Record<string, unknown> | null;
  if (!r || typeof r.withdrawalId !== 'string') return null;
  const askedAt = str(r.requestedAt) ?? str(r.requested_at);
  const status = r.status === 'sent' || r.status === 'cancelled' ? r.status : 'requested';
  return {
    withdrawalId: r.withdrawalId,
    customerName: str(r.customerName) ?? str(r.customer_name),
    customerPhone: str(r.customerPhone) ?? str(r.customer_phone),
    amountPiasters: num(r.amountPiasters) ?? num(r.amount_piasters),
    destination: str(r.destination),
    method: str(r.method),
    status,
    requestedAt: askedAt,
    sentAt: str(r.sentAt) ?? str(r.sent_at),
    hoursWaiting: hoursOf(r, askedAt),
    sentBy: str(r.sentBy) ?? str(r.sent_by),
  };
}

/**
 * The list, in the order the server sent it. Re-sorting here would put the
 * screen and the server in different orders on equal values.
 */
export function parseWithdrawals(data: unknown): WithdrawalRequest[] {
  const rows = (data as { rows?: unknown } | null)?.rows;
  if (!Array.isArray(rows)) return [];
  return rows.map(parseWithdrawal).filter((w): w is WithdrawalRequest => w !== null);
}

/** One page of them, and how many the read matched. */
export interface WithdrawalPage {
  rows: WithdrawalRequest[];
  /**
   * The server's own count, when it sends one. Null means it did not: the page
   * on screen is then all this screen can honestly speak for, and the header
   * says "the last N" rather than implying the list is complete.
   */
  total: number | null;
}

export function parseWithdrawalPage(data: unknown): WithdrawalPage {
  const rows = parseWithdrawals(data);
  const raw = (data as { total?: unknown } | null)?.total;
  const total = typeof raw === 'number' && Number.isFinite(raw) ? Math.max(raw, rows.length) : null;
  return { rows, total };
}
