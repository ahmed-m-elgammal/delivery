// The push for one order status change. The server sends a status code and
// localization keys, never words (AGENTS.md rule 2): the phone looks the keys
// up in its own Arabic and English strings, so the text follows the phone's
// language and nothing translated is stored or sent from here.

export interface Target {
  token: string;
  /** The language that phone reads: ar or en. */
  locale: string;
}

/** A row of push_dispatches: one batch push the server decided to send. */
export interface Dispatch {
  id: string;
  kind: "pool" | "announcement";
  type: string;
  order_id: string | null;
  part_id: string | null;
  announcement_id: string | null;
  state: string;
  started_at: string | null;
}

/** An announcement, in both languages, as stored. */
export interface PendingAnnouncement {
  id: string;
  title_ar: string;
  title_en: string;
  body_ar: string;
  body_en: string;
  image_url: string | null;
  canceled_at: string | null;
}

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

/**
 * The native string name for a status text key. `status.on_the_way` becomes
 * `push_status_on_the_way`: native string names cannot hold a dot. A key that
 * cannot be made into a plain name falls back to the generic update line, so
 * a status Ali adds later still goes out with a sensible line.
 */
export function bodyKey(textKey: string | null): string {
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
  return {
    message: {
      token,
      data: dataFor(n),
      android: {
        priority: "HIGH",
        notification: {
          title_loc_key: TITLE_KEY,
          body_loc_key: body,
          channel_id: CHANNEL_ID,
        },
      },
      apns: {
        headers: { "apns-priority": "10", "apns-push-type": "alert" },
        payload: {
          aps: {
            alert: { "title-loc-key": TITLE_KEY, "loc-key": body },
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

/** The pool push: a free rider hears an order he may take. */
export const POOL_TITLE_KEY = "push_title_new_order";
export const POOL_BODY_KEY = "push_body_new_order";
export const POOL_TYPE = "rider_pool";

/**
 * One FCM message telling a free rider that an order is in the pool. It names
 * the order and the part, so a tap opens that order and a rider who finds it
 * taken sees the truth rather than an empty screen. Keys only, as every order
 * push is (rule 2): the phone renders the words in its own language.
 */
export function buildPoolMessage(token: string, orderId: string, partId: string | null) {
  return {
    message: {
      token,
      data: {
        type: POOL_TYPE,
        order_id: orderId,
        part_id: partId ?? "",
      },
      android: {
        priority: "HIGH",
        notification: {
          title_loc_key: POOL_TITLE_KEY,
          body_loc_key: POOL_BODY_KEY,
          channel_id: CHANNEL_ID,
        },
      },
      apns: {
        headers: { "apns-priority": "10", "apns-push-type": "alert" },
        payload: {
          aps: {
            alert: { "title-loc-key": POOL_TITLE_KEY, "loc-key": POOL_BODY_KEY },
            sound: "default",
          },
        },
      },
    },
  };
}

/**
 * One FCM message carrying an announcement in the language the phone reads.
 * This is the one push that carries words, by Ali's amendment to rule 2: both
 * languages are stored on the row and each phone gets its own. The image, when
 * there is one, goes as Android's big picture and as the iOS attachment the
 * notification service extension downloads.
 */
export function buildAnnouncementMessage(
  target: Target,
  a: PendingAnnouncement,
  orderId: string | null,
) {
  const english = target.locale === "en";
  const title = english ? a.title_en : a.title_ar;
  const body = english ? a.body_en : a.body_ar;
  const image = a.image_url && a.image_url !== "" ? a.image_url : null;

  const notification: Record<string, unknown> = { title, body, channel_id: CHANNEL_ID };
  if (image) notification.image = image;

  const aps: Record<string, unknown> = {
    alert: { title, body },
    sound: "default",
  };
  if (image) aps["mutable-content"] = 1;

  return {
    message: {
      token: target.token,
      data: {
        type: "announcement",
        announcement_id: a.id,
        order_id: orderId ?? "",
        // the same words the notification block carries, so an app that is
        // open can show the announcement itself instead of dropping it
        title,
        body,
      },
      android: { priority: "HIGH", notification },
      apns: {
        headers: { "apns-priority": "10", "apns-push-type": "alert" },
        payload: { aps },
        ...(image ? { fcm_options: { image } } : {}),
      },
    },
  };
}

/** The dispatch id from a request body, or null when it is not one. */
export function dispatchIdFrom(body: unknown): string | null {
  if (typeof body !== "object" || body === null) return null;
  const id = (body as Record<string, unknown>).dispatch_id;
  return typeof id === "string" && UUID.test(id) ? id : null;
}
