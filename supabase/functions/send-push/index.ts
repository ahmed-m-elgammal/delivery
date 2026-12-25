// send-push: delivers pushes through Firebase Cloud Messaging. The database
// calls it (migrations 0047, 0338, 0340) with {"notification_id"} for one
// order status push, or {"dispatch_id"} for one batch: the order pool push or
// an admin announcement.
//
// It sends only what a pending row says, once, so the endpoint is safe to leave
// open without a shared secret: a caller who guesses an id can at most trigger
// a push that was already owed.

import { deliver, deliverDispatch } from "./deliver.ts";
import { readServiceAccount, sendMessage } from "./fcm.ts";
import { dispatchIdFrom, notificationIdFrom } from "./payload.ts";
import { restStore } from "./store.ts";

function reply(status: number, body: unknown): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return reply(405, { error: "method_not_allowed" });
  const body = await req.json().catch(() => null);
  const notificationId = notificationIdFrom(body);
  const dispatchId = dispatchIdFrom(body);
  if (!notificationId && !dispatchId) return reply(400, { error: "invalid_id" });

  try {
    const sa = readServiceAccount(Deno.env.get("FCM_SERVICE_ACCOUNT_JSON"));
    const store = restStore(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
    );
    const send = (m: unknown) => sendMessage(sa, m);
    return reply(
      200,
      notificationId
        ? await deliver(notificationId, store, send)
        : await deliverDispatch(dispatchId!, store, send),
    );
  } catch (e) {
    // the row stays pending; the message never carries a secret
    console.error("send-push failed:", (e as Error).message);
    return reply(500, { error: "send_failed" });
  }
});
