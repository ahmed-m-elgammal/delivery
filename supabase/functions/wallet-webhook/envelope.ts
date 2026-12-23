// The gateway's envelope, turned into the rows this system stores.
//
// One envelope per message, reused verbatim across retries (14 by default,
// doubling from ten seconds, about two days), so the identity of a message is
// (deviceId, messageId) and never messageId alone: the ids are only unique
// inside one device, and a device swap reuses them. The store below inserts
// with ignore-duplicates on that pair, which is what makes a retry a no-op.

import { canonicalPhone, type ParsedTransfer, parseVodafoneCashMessage } from "./vodafone.ts";

export interface InboundRow {
  device_id: string;
  message_id: string;
  webhook_event_id: string | null;
  webhook_id: string | null;
  kind: ParsedTransfer["kind"];
  /** which reader read it: arabic, english (the InstaPay route) or unknown */
  parse_template: ParsedTransfer["template"];
  sender_id: string | null;
  /**
   * Which SIM took the message, from the payload's simNumber (the slot index).
   * Two wallets live on one handset, so this and recipient_wallet are how the
   * money is attributed to one of them. Null when the phone does not say.
   */
  sim_number: number | null;
  /** the handset's own number that received it, normalised, when reported */
  recipient_wallet: string | null;
  payee_wallet: string | null;
  raw_text: string;
  received_at: string | null;
  parsed_amount_piasters: number | null;
  parsed_payer_wallet: string | null;
  parsed_payer_name: string | null;
  parsed_balance_piasters: number | null;
  parsed_reference: string | null;
  message_at: string | null;
  parse_status: ParsedTransfer["status"];
  parse_notes: string[];
}

interface SmsPayload {
  messageId?: unknown;
  message?: unknown;
  sender?: unknown;
  recipient?: unknown;
  simNumber?: unknown;
  receivedAt?: unknown;
  // the outbound events (sms:sent, sms:delivered, sms:failed, sms:cancelled)
  reason?: unknown;
  sentAt?: unknown;
  deliveredAt?: unknown;
  failedAt?: unknown;
  cancelledAt?: unknown;
}

/**
 * What the phone reports about a message it was asked to send. These are the
 * three answers a send gets - sent, delivered, failed - plus cancelled for a
 * message aborted while it was still pending.
 */
export type DeliveryEvent = "sms:sent" | "sms:delivered" | "sms:failed" | "sms:cancelled";

const DELIVERY_EVENTS: DeliveryEvent[] = [
  "sms:sent",
  "sms:delivered",
  "sms:failed",
  "sms:cancelled",
];

export interface DeliveryRow {
  device_id: string;
  message_id: string;
  event: DeliveryEvent;
  sim_number: number | null;
  recipient: string | null;
  /** why it failed, when the phone says (e.g. RESULT_ERROR_LIMIT_EXCEEDED) */
  reason: string | null;
  occurred_at: string | null;
  webhook_event_id: string | null;
}

interface Envelope {
  id?: unknown;
  webhookId?: unknown;
  event?: unknown;
  deviceId?: unknown;
  payload?: unknown;
}

function text(value: unknown): string | null {
  return typeof value === "string" && value.trim() !== "" ? value : null;
}

/**
 * The SIM number, in the gateway's own numbering: 1 is the main SIM, 2 the
 * second, up to 3 (its published send API documents simNumber as 1-3, and the
 * phone sends slotIndex + 1). A 0 is not a SIM under that numbering, so it is
 * treated as "the phone did not say" rather than as a fourth slot.
 */
function simNumber(value: unknown): number | null {
  const n = typeof value === "number" ? value : Number(text(value) ?? Number.NaN);
  return Number.isInteger(n) && n >= 1 ? n : null;
}

/**
 * A timestamp the database will accept, or null. The phone's clock string is
 * passed through as it arrives, so it is checked here: one unparseable row must
 * not make the whole envelope fail to store, which would have the phone retry a
 * message that can never be stored.
 */
function instant(value: unknown): string | null {
  const s = text(value);
  return s !== null && !Number.isNaN(Date.parse(s)) ? s : null;
}

/**
 * Every SMS in the body, from either an individual event or a batch, as rows.
 * Anything that is not an SMS event is ignored: this function only stores what
 * a wallet message could be, and the parse decides the rest.
 */
export function toInboundRows(body: unknown, timeZone = "Africa/Cairo"): InboundRow[] {
  const envelope = (body ?? {}) as Envelope;
  const deviceId = text(envelope.deviceId);
  const event = text(envelope.event);
  if (!deviceId || !event) return [];
  if (event !== "sms:received" && event !== "sms:batch:received") return [];

  const payload = (envelope.payload ?? {}) as { messages?: unknown } & SmsPayload;
  const list: SmsPayload[] = Array.isArray(payload.messages)
    ? (payload.messages as SmsPayload[])
    : [payload];

  const rows: InboundRow[] = [];
  for (const item of list) {
    const messageId = text(item.messageId);
    const message = text(item.message);
    if (!messageId || message === null) continue;
    const parsed = parseVodafoneCashMessage(message, timeZone);
    // the table refuses a zero or negative amount, and a genuine zero is not a
    // payment: it is stored with no amount and a note saying so, and reaches the
    // queue instead of failing the insert
    const amount = parsed.amountPiasters !== null && parsed.amountPiasters > 0
      ? parsed.amountPiasters
      : null;
    const notes = parsed.amountPiasters !== null && amount === null
      ? [...parsed.notes, "amount_not_positive"]
      : parsed.notes;
    rows.push({
      device_id: deviceId,
      message_id: messageId,
      webhook_event_id: text(envelope.id),
      webhook_id: text(envelope.webhookId),
      kind: parsed.kind,
      parse_template: parsed.template,
      sender_id: text(item.sender),
      sim_number: simNumber(item.simNumber),
      recipient_wallet: canonicalPhone(text(item.recipient)),
      payee_wallet: parsed.payeeWallet,
      raw_text: message,
      received_at: instant(item.receivedAt),
      parsed_amount_piasters: amount,
      parsed_payer_wallet: parsed.payerWallet,
      parsed_payer_name: parsed.payerName,
      parsed_balance_piasters: parsed.balancePiasters,
      parsed_reference: parsed.reference,
      message_at: parsed.messageAt,
      parse_status: parsed.status,
      parse_notes: notes,
    });
  }
  return rows;
}

/**
 * The phone's report on a message it sent, or nothing.
 *
 * A delivery report is not a payment and is never parsed as one. It is stored
 * because without it "sent" in our ledger only means the cloud accepted the
 * job: a message the app refused to send (no simNumber, a dead SIM, no credit)
 * looked exactly like one that arrived. One event, one row, keyed by
 * (deviceId, messageId, event) so the gateway's retries are the same row.
 */
export function toDeliveryRows(body: unknown): DeliveryRow[] {
  const envelope = (body ?? {}) as Envelope;
  const deviceId = text(envelope.deviceId);
  const event = text(envelope.event);
  if (!deviceId || event === null) return [];
  if (!DELIVERY_EVENTS.includes(event as DeliveryEvent)) return [];

  const payload = (envelope.payload ?? {}) as SmsPayload;
  const messageId = text(payload.messageId);
  if (!messageId) return [];

  return [{
    device_id: deviceId,
    message_id: messageId,
    event: event as DeliveryEvent,
    sim_number: simNumber(payload.simNumber),
    recipient: text(payload.recipient),
    reason: text(payload.reason),
    // each event carries its own time and none carries another's: a delivered
    // event has deliveredAt, a failed one failedAt and a reason
    occurred_at: instant(
      payload.sentAt ?? payload.deliveredAt ?? payload.failedAt ?? payload.cancelledAt,
    ),
    webhook_event_id: text(envelope.id),
  }];
}
