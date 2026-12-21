// The gateway's send API, and the one sentence the customer reads.
//
// The API is the documented one: POST {base}/3rdparty/v1/messages with HTTP
// basic auth (the username and password the app shows on its Home tab), a
// textMessage, the recipient in phoneNumbers and our own id. Passing an id is
// what makes a retry safe: the gateway is documented to use a supplied id
// rather than mint one, so the same step sent twice is one message.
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
}

export interface SendRequest {
  id: string;
  phone: string;
  text: string;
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

/** The id we hand the gateway: one per row, stable across retries. */
export function gatewayId(rowId: string): string {
  return `wallet-${rowId.replace(/-/g, "").slice(0, 24)}`;
}

export function sendRequest(row: SmsRow): SendRequest {
  return {
    id: gatewayId(row.id),
    phone: (row.phone ?? "").replace(/[^0-9+]/g, ""),
    text: smsText(row),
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
