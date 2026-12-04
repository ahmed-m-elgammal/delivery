// Deliver one pending notification to every device its customer registered.

import { buildMessage, isDeadToken } from "./payload.ts";
import type { Store } from "./store.ts";
import type { SendResult } from "./fcm.ts";

export type Sender = (message: unknown) => Promise<SendResult>;

export interface Outcome {
  result: "sent" | "failed" | "skipped";
  sent: number;
  dropped: number;
}

/**
 * A notification that is not pending is skipped, so a repeated call for the
 * same id cannot push twice. A customer with no registered device is marked
 * failed: there was nobody to tell. A push that fails for a reason other than
 * a dead token is also marked failed; a later sweep may retry it.
 */
export async function deliver(
  id: string,
  store: Store,
  send: Sender,
): Promise<Outcome> {
  const n = await store.notification(id);
  if (!n || n.delivery_state !== "pending") {
    return { result: "skipped", sent: 0, dropped: 0 };
  }
  const tokens = await store.tokens(n.user_id);
  let sent = 0;
  let dropped = 0;
  for (const token of tokens) {
    const res = await send(buildMessage(token, n));
    if (res.ok) {
      sent++;
    } else if (isDeadToken(res.status, res.body)) {
      await store.dropToken(token);
      dropped++;
    }
  }
  const result = sent > 0 ? "sent" : "failed";
  await store.finish(id, result);
  return { result, sent, dropped };
}
