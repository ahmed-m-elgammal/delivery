// The gateway's send API, and the one sentence the customer reads.
//
// The API is the documented one: POST {base}/3rdparty/v1/messages with HTTP
// basic auth (the username and password the app shows on its Home tab), a
// textMessage, the recipient in phoneNumbers and our own id. Passing an id is
// what makes a retry safe: the gateway is documented to use a supplied id
// rather than mint one, so the same step sent twice is one message.
//
// The SIM is not optional. The adopted app refuses a send that carries no
// simNumber (its SimSelector throws "simNumber is required"), and the vendor
// cloud accepts the job anyway with a 202, so a send without one is recorded as
// sent while the customer receives nothing. The slot is the one the money
// arrived on: the server is the only side that knows which wallet took the
// payment, and the inbound row carries it (0246). The gateway numbers SIMs 1 to
// 3 from the phone's own slotIndex + 1, so 1 is the main SIM.
//
// The wording lives here, in code, and not in the settings table: setting_rules
// has no text kind (0061 says not to widen it), so an SMS sentence cannot be a
// dashboard value without opening that up. Changing this sentence is therefore
// a code change and a deploy, not an edit Ali can make himself. The message the
// function actually sent is written back onto the row, so the record is the
// words, not a template that has moved on.

export const PAID_SMS = "وصلنا مبلغ {amount} جنيه من محفظتك، وطلبك رقم {code} اتدفع. شكراً ليك.";

export interface SmsRow {
  id: string;
  phone: string | null;
  order_code: string | null;
  amount_piasters: number | null;
  attempts: number;
  /** The SIM that took the money: 1 is the main wallet, 2 the overflow. */
  sim_number: number | null;
  /**
   * Which send this row is on (0278): 1 for the first, one more each time an
   * admin tries it again. Null on a row written before the column existed.
   */
  send_attempt: number | null;
}

export interface SendRequest {
  id: string;
  phone: string;
  text: string;
  simNumber: number;
  /** Which send of this row it is (0278): the write-back is conditional on it. */
  attempt: number;
}

export interface SendResult {
  ok: boolean;
  status: number;
  body: string;
}

/** 500 -> "5", 507 -> "5.07": money as the customer sees it, never 5.00. */
export function egp(piasters: number | null): string {
  if (piasters === null) return "0";
  const whole = Math.floor(piasters / 100);
  const cents = piasters % 100;
  return cents === 0 ? String(whole) : `${whole}.${String(cents).padStart(2, "0")}`;
}

export function smsText(row: Pick<SmsRow, "order_code" | "amount_piasters">): string {
  return PAID_SMS
    .replace("{amount}", egp(row.amount_piasters))
    .replace("{code}", row.order_code ?? "");
}

/**
 * The id we hand the gateway: one per row and attempt, stable across retries.
 *
 * The first send keeps the id it has always had. Every later attempt is its own
 * message, because a retry that carries the first attempt's id is the same
 * message to the gateway: it answers 409, nothing is sent, and the admin's "send
 * again" tells the customer nothing (0278).
 */
export function gatewayId(rowId: string, attempt = 1): string {
  const base = `wallet-${rowId.replace(/-/g, "").slice(0, 24)}`;
  return attempt >= 2 ? `${base}-r${attempt}` : base;
}

/**
 * Which SIM to send from: the one the money arrived on, so the customer sees
 * the number they paid, and the main SIM (1) when the row does not say.
 *
 * 1 to 3 is the gateway's own numbering, not a zero-based index: its published
 * send API documents simNumber as "SIM card slot number (1-3)", and the phone
 * sends slotIndex + 1. A 0 or anything below 1 means the row has no usable
 * slot, which is a send from the main SIM.
 */
export function simSlot(simNumber: number | null): number {
  return typeof simNumber === "number" && Number.isInteger(simNumber) && simNumber >= 1
    ? simNumber
    : 1;
}

export function sendRequest(row: SmsRow): SendRequest {
  const attempt = row.send_attempt ?? 1;
  return {
    id: gatewayId(row.id, attempt),
    phone: (row.phone ?? "").replace(/[^0-9+]/g, ""),
    text: smsText(row),
    simNumber: simSlot(row.sim_number),
    attempt,
  };
}

export async function send(
  base: string,
  username: string,
  password: string,
  request: SendRequest,
  deviceId?: string,
): Promise<SendResult> {
  const auth = btoa(`${username}:${password}`);
  const body: Record<string, unknown> = {
    id: request.id,
    textMessage: { text: request.text },
    phoneNumbers: [request.phone],
    simNumber: request.simNumber,
  };
  if (deviceId) body.deviceId = deviceId;

  const res = await fetch(`${base.replace(/\/$/, "")}/3rdparty/v1/messages`, {
    method: "POST",
    headers: {
      Authorization: `Basic ${auth}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify(body),
  });
  return { ok: res.ok, status: res.status, body: await res.text() };
}
