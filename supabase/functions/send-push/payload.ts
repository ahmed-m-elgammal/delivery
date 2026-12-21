// The push for one order status change. The server sends a status code and
// localization keys, never words (AGENTS.md rule 2): the phone looks the keys
// up in its own Arabic and English strings, so the text follows the phone's
// language and nothing translated is stored or sent from here.

export interface PendingNotification {
  id: string;
  user_id: string;
  order_id: string | null;
  // the bag the push is about: a rider's card is one part, and two bags of one
  // order are two cards, so the phone needs the part to open the right one
  part_id: string | null;
  status_code: string | null;
  text_key: string | null;
  type: string;
  delivery_state: string;
}

/** The title key every order push shares. */
export const TITLE_KEY = "push_title_order";

/** The title a balance push carries: it is about money, not an order. */
export const BALANCE_TITLE_KEY = "push_title_balance";

/**
 * The keys that are not a status. A credit is not a step an order moved to,
 * so it cannot be spelled `status.<code>`; the name it maps to is the one the
 * phone has in its own strings (packages/notifications/lib/l10n).
 */
const OTHER_KEYS: Record<string, string> = {
  "wallet.credit_landed": "push_status_wallet_credit",
  "wallet.refund_returned": "push_status_wallet_returned",
};

export function titleKey(textKey: string | null): string {
  return textKey !== null && textKey in OTHER_KEYS ? BALANCE_TITLE_KEY : TITLE_KEY;
}

/**
 * The native string name for a status text key. `status.on_the_way` becomes
 * `push_status_on_the_way`: native string names cannot hold a dot. A key that
 * cannot be made into a plain name falls back to the generic update line, so
 * a status Ali adds later still goes out with a sensible line.
 */
export function bodyKey(textKey: string | null): string {
  if (textKey !== null && textKey in OTHER_KEYS) return OTHER_KEYS[textKey];
  const name = (textKey ?? "").replace(/^status\./, "");
  return /^[a-z][a-z0-9_]*$/.test(name) ? `push_status_${name}` : "push_status_updated";
}

/** What the app reads when the push is tapped or arrives in the foreground. */
export function dataFor(n: PendingNotification): Record<string, string> {
  return {
    type: n.type,
    notification_id: n.id,
    order_id: n.order_id ?? "",
    part_id: n.part_id ?? "",
    status_code: n.status_code ?? "",
    text_key: n.text_key ?? "",
  };
}

/**
 * The Android channel every order push uses. The app creates it (OrderUpdatesChannel.kt) and
 * names it as the manifest default. Never change the id after release: a new id resets every
 * customer's notification settings for the old channel.
 */
export const CHANNEL_ID = "order_updates";

/** One FCM HTTP v1 message for one device token. */
export function buildMessage(token: string, n: PendingNotification) {
  const body = bodyKey(n.text_key);
  const title = titleKey(n.text_key);
  return {
    message: {
      token,
      data: dataFor(n),
      android: {
        priority: "HIGH",
        notification: {
          title_loc_key: title,
          body_loc_key: body,
          channel_id: CHANNEL_ID,
        },
      },
      apns: {
        headers: { "apns-priority": "10", "apns-push-type": "alert" },
        payload: {
          aps: {
            alert: { "title-loc-key": title, "loc-key": body },
            sound: "default",
          },
        },
      },
    },
  };
}

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

/** The id from a request body, or null when it is not a notification id. */
export function notificationIdFrom(body: unknown): string | null {
  if (typeof body !== "object" || body === null) return null;
  const id = (body as Record<string, unknown>).notification_id;
  return typeof id === "string" && UUID.test(id) ? id : null;
}

/** FCM answers a dead token with 404 or the UNREGISTERED error code. */
export function isDeadToken(status: number, body: unknown): boolean {
  if (status === 404) return true;
  const details = (body as { error?: { details?: { errorCode?: string }[] } })
    ?.error?.details;
  return Array.isArray(details) &&
    details.some((d) => d?.errorCode === "UNREGISTERED");
}
