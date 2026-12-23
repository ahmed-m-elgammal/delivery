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
  /** when the money became owed back, if it is money held for nobody (0276) */
  refundOwedAt: string | null;
  /** when it was handed back: this is what clears the row */
  refundedAt: string | null;
  /**
   * The claim the refund belongs to, when the money paid an order that then
   * died. Null for money that never had an order: that refund is cleared on the
   * message itself, and the row says which call the admin action has to make.
   */
  refundClaimId: string | null;
  /**
   * What the admin wrote when he cleared it. Present means a person cleared it
   * and said how, so the screen repeats his words instead of assuming the money
   * went to a balance.
   */
  refundNote: string | null;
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
  | 'cancel'
  | 'refundDone';

// The confirmation texts and their delivery reports live in wallet-sends.ts and
// are re-exported here, so every screen keeps importing one module.
export {
  parseConfirmationTexts,
  type ConfirmationText,
  type DeliveryReport,
  type DeliveryState,
} from './wallet-sends.ts';

// The refusal vocabulary lives in wallet-refusals.ts and is re-exported here, so
// every screen keeps importing one module.
export {
  WalletRefusalError,
  refusalOf,
  walletFailureFor,
  walletRefusalFor,
  type WalletFailure,
  type WalletRefusal,
} from './wallet-refusals.ts';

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
    refundOwedAt: str(r.refundOwedAt),
    refundedAt: str(r.refundedAt),
    refundClaimId: str(r.refundClaimId),
    refundNote: str(r.refundNote) ?? str(r.refund_note),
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

/** A refund row still waiting for the money to go back. */
export function refundStillOwed(m: InboundMessage): boolean {
  return m.outcome === 'refund' && m.refundedAt === null;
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
