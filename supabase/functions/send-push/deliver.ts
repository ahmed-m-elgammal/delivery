// Deliver one pending notification to every device its customer registered,
// and one pending dispatch to every phone it is meant for.

import {
  buildAnnouncementMessage,
  buildMessage,
  buildPoolMessage,
  isDeadToken,
  type Target,
} from "./payload.ts";
import type { DispatchResult, Store } from "./store.ts";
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

/**
 * One batch push: the order pool push, or an announcement. The dispatch row is
 * claimed first, so a trigger and the minute sweep that both reach the same
 * row send it once. The targets are resolved here, in this one invocation, and
 * every phone is sent inside it: that is what keeps a pool push to one call
 * per order however many riders are free.
 *
 * A pool push with nobody free is recorded as skipped, not failed: an empty
 * pool is a normal evening. An announcement with no device left is failed,
 * because there was somebody to tell when it was written.
 */
export async function deliverDispatch(
  id: string,
  store: Store,
  send: Sender,
): Promise<Outcome> {
  const d = await store.dispatch(id);
  if (!d || d.state !== "pending") {
    return { result: "skipped", sent: 0, dropped: 0 };
  }
  if (!(await store.startDispatch(id))) {
    return { result: "skipped", sent: 0, dropped: 0 };
  }

  let targets: Target[] = [];
  let build: (t: Target) => unknown;

  if (d.kind === "pool") {
    if (!d.order_id) {
      await store.finishDispatch(id, result("skipped", 0, 0, 0, 0, "no_order"));
      return { result: "skipped", sent: 0, dropped: 0 };
    }
    const orderId = d.order_id;
    targets = await store.poolTargets(orderId);
    if (targets.length === 0) {
      await store.finishDispatch(id, result("skipped", 0, 0, 0, 0, "nobody_free"));
      return { result: "skipped", sent: 0, dropped: 0 };
    }
    build = (t) => buildPoolMessage(t.token, orderId, d.part_id);
  } else {
    const a = d.announcement_id ? await store.announcement(d.announcement_id) : null;
    if (!a) {
      await store.finishDispatch(id, result("skipped", 0, 0, 0, 0, "no_announcement"));
      return { result: "skipped", sent: 0, dropped: 0 };
    }
    if (a.canceled_at) {
      await store.finishDispatch(id, result("skipped", 0, 0, 0, 0, "canceled"));
      return { result: "skipped", sent: 0, dropped: 0 };
    }
    targets = await store.announcementTargets();
    if (targets.length === 0) {
      await store.finishDispatch(id, result("failed", 0, 0, 0, 0, "no_devices"));
      return { result: "failed", sent: 0, dropped: 0 };
    }
    build = (t) => buildAnnouncementMessage(t, a, d.order_id);
  }

  let sent = 0;
  let dropped = 0;
  let failed = 0;
  for (const target of targets) {
    const res = await send(build(target));
    if (res.ok) {
      sent++;
    } else if (isDeadToken(res.status, res.body)) {
      await store.dropToken(target.token);
      dropped++;
    } else {
      failed++;
    }
  }

  const state = sent > 0 ? "sent" : "failed";
  await store.finishDispatch(id, result(state, targets.length, sent, dropped, failed));
  return { result: state, sent, dropped };
}

function result(
  state: "sent" | "failed" | "skipped",
  targets: number,
  sent: number,
  dropped: number,
  failed: number,
  note?: string,
): DispatchResult {
  return { state, targets, sent, dropped, failed, note };
}
