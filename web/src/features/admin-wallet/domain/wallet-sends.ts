// What happened to a confirmation text, and the words this screen may use for it.
//
// The delivery report is the only thing that can say "delivered": the gateway
// accepting a text says nothing about whether the phone sent it, and a customer
// who never got his "paid" message is the reason this exists. It lives apart
// from wallet.ts because the order of its rules is the whole function, and the
// file it came from was over the cap.

/**
 * What happened to a confirmation text, as far as this screen can tell.
 *
 * `unconfirmed` is the honest name for the ordinary case: the outbox sent it and
 * no delivery report has come back. It is not delivered, and it is not failed -
 * drawing either would be inventing a fact.
 */
export type DeliveryState =
  | 'queued'
  | 'sent'
  | 'delivered'
  | 'failed'
  | 'cancelled'
  | 'unconfirmed';

/** One delivery report, as the trigger wrote it onto the row. */
export interface DeliveryReport {
  state: string | null;
  at: string | null;
}

/** One confirmation SMS, from wallet_payment_sms (0244, plus the report). */
export interface ConfirmationText {
  id: string;
  orderCode: string | null;
  phone: string | null;
  amountPiasters: number | null;
  attempts: number;
  lastError: string | null;
  createdAt: string | null;
  /** the outbox's own state: pending, sending, sent or failed */
  state: string;
  deliveryState: DeliveryState;
  deliveredAt: string | null;
}

const DELIVERY_STATES: DeliveryState[] = [
  'queued',
  'sent',
  'delivered',
  'failed',
  'cancelled',
  'unconfirmed',
];

/**
 * The delivery state, from the report when there is one and from the outbox
 * when there is not. A report is the only thing that can say "delivered"; a row
 * with none is queued if the outbox still holds it, failed if the outbox gave
 * up, and unconfirmed otherwise.
 */
function deliveryStateOf(outbox: string, report: DeliveryReport | undefined): DeliveryState {
  const reported = report?.state;
  if (typeof reported === 'string' && DELIVERY_STATES.includes(reported as DeliveryState)) {
    return reported as DeliveryState;
  }
  if (outbox === 'failed') return 'failed';
  if (outbox === 'pending' || outbox === 'sending') return 'queued';
  return 'unconfirmed';
}

export function parseConfirmationTexts(
  data: unknown,
  reports: Record<string, DeliveryReport> = {},
): ConfirmationText[] {
  const list = Array.isArray(data) ? data : [];
  const out: ConfirmationText[] = [];
  for (const item of list) {
    const r = item as Record<string, unknown> | null;
    if (!r || typeof r.id !== 'string') continue;
    const outbox = typeof r.state === 'string' ? r.state : '';
    const report = reports[r.id];
    out.push({
      id: r.id,
      orderCode: str(r.order_code),
      phone: str(r.phone),
      amountPiasters: num(r.amount_piasters),
      attempts: num(r.attempts) ?? 0,
      lastError: str(r.last_error),
      createdAt: str(r.created_at),
      state: outbox,
      deliveryState: deliveryStateOf(outbox, report),
      deliveredAt: report?.at ?? null,
    });
  }
  return out;
}

function str(value: unknown): string | null {
  return typeof value === 'string' && value !== '' ? value : null;
}

function num(value: unknown): number | null {
  return typeof value === 'number' && Number.isFinite(value) ? value : null;
}
