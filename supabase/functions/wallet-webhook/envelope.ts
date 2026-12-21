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

/** The SIM slot index. The gateway sends it as a number, but tolerate a string. */
function simNumber(value: unknown): number | null {
  const n = typeof value === "number" ? value : Number(text(value) ?? Number.NaN);
  return Number.isInteger(n) && n >= 0 ? n : null;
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
      received_at: text(item.receivedAt),
      parsed_amount_piasters: parsed.amountPiasters,
      parsed_payer_wallet: parsed.payerWallet,
      parsed_payer_name: parsed.payerName,
      parsed_balance_piasters: parsed.balancePiasters,
      parsed_reference: parsed.reference,
      message_at: parsed.messageAt,
      parse_status: parsed.status,
      parse_notes: parsed.notes,
    });
  }
  return rows;
}
