// What the wallet queue screen reads, and the words it may not invent.
//
// The server decides every row: which message is still unmatched, what the
// parser made of it, and whether its balance chains (0238). This file only
// shapes that JSON for the screen and maps a failure to a key the i18n
// dictionaries own (AGENTS.md rule 2: no sentence is built here).

export type WalletChain = 'ok' | 'broken' | 'unknown';

/**
 * What happened to one message, decided by the server (0246): matched to an
 * order, a duplicate of money already counted, waiting for an order, unreadable
 * (the queue), or dismissed by an admin. The screen filters on these and never
 * works one out for itself.
 */
export type WalletOutcome =
  | 'matched'
  | 'unmatched'
  | 'duplicate'
  | 'waiting'
  | 'outgoing'
  | 'dismissed'
  | 'refund';

export const WALLET_OUTCOMES: WalletOutcome[] = [
  'matched',
  'waiting',
  'unmatched',
  'duplicate',
  'outgoing',
  'refund',
  'dismissed',
];

function outcome(value: unknown): WalletOutcome {
  return WALLET_OUTCOMES.includes(value as WalletOutcome) ? (value as WalletOutcome) : 'unmatched';
}

export interface InboundMessage {
  id: string;
  kind: string;
  /** the SMS sender exactly as the phone reported it */
  senderId: string | null;
  rawText: string;
  receivedAt: string | null;
  messageAt: string | null;
  parseStatus: string;
  parseNotes: string[];
  amountPiasters: number | null;
  payerWallet: string | null;
  payerName: string | null;
  payeeWallet: string | null;
  balancePiasters: number | null;
  reference: string | null;
  chain: WalletChain;
  outcome: WalletOutcome;
  /** the wallet the money reached, and the SIM it arrived on (two per handset) */
  wallet: string | null;
  /** true when the message names a wallet number that is not one of ours */
  walletUnconfigured: boolean;
  simNumber: number | null;
  recipientWallet: string | null;
  status: string;
  matchKind: string | null;
  matchedOrderCode: string | null;
}

export interface OrderMatch {
  id: string;
  code: string;
  totalPiasters: number;
  status: string;
}

/** One page of the ledger: its rows, and how many rows the filter matched. */
export interface LedgerPage {
  rows: InboundMessage[];
  /** Every message the filter matched, not just the ones on this page. */
  total: number;
}

/**
 * The page, with its total. A server that answers without a total is read as
 * "this is everything", which is the safe reading: it shows no "of N" line and
 * offers no next page rather than inventing a number.
 */
export function parseLedgerPage(data: unknown): LedgerPage {
  const rows = parseInboundList(data);
  const total = num((data as { total?: unknown } | null)?.total);
  return { rows, total: total === null ? rows.length : Math.max(total, rows.length) };
}

/** One confirmation SMS that gave up, from wallet_payment_sms (0244). */
export interface FailedSend {
  id: string;
  orderCode: string | null;
  phone: string | null;
  amountPiasters: number | null;
  attempts: number;
  lastError: string | null;
  createdAt: string | null;
}

export function parseSends(data: unknown): FailedSend[] {
  const list = Array.isArray(data) ? data : [];
  const out: FailedSend[] = [];
  for (const item of list) {
    const r = item as Record<string, unknown> | null;
    if (!r || typeof r.id !== 'string') continue;
    out.push({
      id: r.id,
      orderCode: str(r.order_code),
      phone: str(r.phone),
      amountPiasters: num(r.amount_piasters),
      attempts: num(r.attempts) ?? 0,
      lastError: str(r.last_error),
      createdAt: str(r.created_at),
    });
  }
  return out;
}

/** One wallet's running totals, from wallet_cap_status (0246). */
export interface WalletCap {
  wallet: string | null;
  dayReceivedPiasters: number;
  dayCapPiasters: number;
  dayRemainingPiasters: number;
  monthRemainingPiasters: number;
  monthCapPiasters: number;
  acceptsMore: boolean;
}

/** The switch the checkout reads, and the strip this screen shows. */
export interface CheckoutCap {
  /** the number checkout should show, or null for cash on delivery */
  wallet: string | null;
  offersWallet: boolean;
  reason: 'ok' | 'both_full_for_day' | 'both_full_for_month' | 'one_out_for_month';
  wallets: WalletCap[];
}

function capEntry(value: unknown): WalletCap | null {
  const w = value as Record<string, unknown> | null;
  if (!w) return null;
  return {
    wallet: str(w.wallet),
    dayReceivedPiasters: num(w.dayReceivedPiasters) ?? 0,
    dayCapPiasters: num(w.dayCapPiasters) ?? 0,
    dayRemainingPiasters: num(w.dayRemainingPiasters) ?? 0,
    monthRemainingPiasters: num(w.monthRemainingPiasters) ?? 0,
    monthCapPiasters: num(w.monthCapPiasters) ?? 0,
    acceptsMore: w.acceptsMore === true,
  };
}

/** A malformed answer is no cap strip at all, never a guessed one. */
export function parseCheckoutCap(data: unknown): CheckoutCap | null {
  const d = data as Record<string, unknown> | null;
  if (!d || typeof d.offersWallet !== 'boolean') return null;
  const list = Array.isArray(d.wallets) ? d.wallets : [];
  const reason =
    d.reason === 'ok' || d.reason === 'both_full_for_month' || d.reason === 'one_out_for_month'
      ? d.reason
      : 'both_full_for_day';
  return {
    wallet: str(d.wallet),
    offersWallet: d.offersWallet,
    reason,
    wallets: list.map(capEntry).filter((w): w is WalletCap => w !== null),
  };
}

/** Which call failed, so one failure string is not shown in three places. */
export type WalletFailureFrom =
  | 'load'
  | 'attach'
  | 'dismiss'
  | 'search'
  | 'restore'
  | 'retry'
  | 'sent'
  | 'cancel';

export type WalletFailure =
  | 'unavailable'
  | 'adminOnly'
  | 'notFound'
  | 'alreadyDecided'
  | 'orderPaid'
  | 'noReason'
  | 'notDismissed'
  | 'noPhone'
  | 'noAmount'
  | 'unknown';

function str(value: unknown): string | null {
  return typeof value === 'string' && value !== '' ? value : null;
}

function num(value: unknown): number | null {
  return typeof value === 'number' && Number.isFinite(value) ? value : null;
}

/** One row of admin_wallet_inbound. A malformed row is dropped, not guessed at. */
export function parseInbound(row: unknown): InboundMessage | null {
  const r = row as Record<string, unknown> | null;
  if (!r || typeof r.id !== 'string' || typeof r.rawText !== 'string') return null;
  const chain = r.chain === 'ok' || r.chain === 'broken' ? r.chain : 'unknown';
  const notes = Array.isArray(r.parseNotes)
    ? r.parseNotes.filter((n): n is string => typeof n === 'string')
    : [];
  return {
    id: r.id,
    kind: typeof r.kind === 'string' ? r.kind : 'unknown',
    senderId: str(r.senderId),
    rawText: r.rawText,
    receivedAt: str(r.receivedAt),
    messageAt: str(r.messageAt),
    parseStatus: typeof r.parseStatus === 'string' ? r.parseStatus : 'unparsed',
    parseNotes: notes,
    amountPiasters: num(r.amountPiasters),
    payerWallet: str(r.payerWallet),
    payerName: str(r.payerName),
    payeeWallet: str(r.payeeWallet),
    balancePiasters: num(r.balancePiasters),
    reference: str(r.reference),
    chain,
    outcome: outcome(r.outcome),
    wallet: str(r.wallet),
    walletUnconfigured: r.walletUnconfigured === true,
    simNumber: num(r.simNumber),
    recipientWallet: str(r.recipientWallet),
    status: typeof r.status === 'string' ? r.status : 'unmatched',
    matchKind: str(r.matchKind),
    matchedOrderCode: str(r.matchedOrderCode),
  };
}

export function parseInboundList(data: unknown): InboundMessage[] {
  const rows = (data as { rows?: unknown } | null)?.rows;
  if (!Array.isArray(rows)) return [];
  return rows.map(parseInbound).filter((m): m is InboundMessage => m !== null);
}

/** One result of admin_orders_search, the order an admin may attach to. */
export function parseOrderMatches(data: unknown): OrderMatch[] {
  const rows = (data as { orders?: unknown; rows?: unknown } | null);
  const list = Array.isArray(rows?.orders) ? rows.orders : Array.isArray(rows?.rows) ? rows.rows : [];
  const out: OrderMatch[] = [];
  for (const item of list) {
    const r = item as Record<string, unknown> | null;
    if (!r || typeof r.id !== 'string') continue;
    out.push({
      id: r.id,
      code: typeof r.code === 'string' ? r.code : '',
      totalPiasters: num(r.totalPiasters) ?? 0,
      status: typeof r.statusCode === 'string' ? r.statusCode : '',
    });
  }
  return out;
}

/**
 * A refused call, as a key the dictionaries own. The server answers with a
 * PostgREST error whose message carries the rule that stopped it (0238), so the
 * mapping is on the message, not on a guessed HTTP shape.
 */
export function walletFailureFor(error: { message?: string; code?: string } | null): WalletFailure {
  const message = (error?.message ?? '').toLowerCase();
  if (message === '' || message === 'unavailable') return 'unavailable';
  if (message.includes('admin only') || message.includes('not your order')) return 'adminOnly';
  if (message.includes('not found')) return 'notFound';
  if (message.includes('already paid')) return 'orderPaid';
  if (message.includes('not dismissed')) return 'notDismissed';
  if (message.includes('no phone')) return 'noPhone';
  if (message.includes('no amount')) return 'noAmount';
  if (message.includes('already')) return 'alreadyDecided';
  if (message.includes('say why')) return 'noReason';
  return 'unknown';
}

/** The parsed fields, in the order the screen lists them. */
export function parsedFields(m: InboundMessage): Array<{ key: string; value: string | null }> {
  return [
    { key: 'amount', value: m.amountPiasters === null ? null : String(m.amountPiasters) },
    { key: 'reference', value: m.reference },
    { key: 'payer', value: m.payerWallet },
    { key: 'payerName', value: m.payerName },
    { key: 'balance', value: m.balancePiasters === null ? null : String(m.balancePiasters) },
  ];
}
