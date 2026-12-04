// send-push: delivers one order status notification through Firebase Cloud
// Messaging. The database calls it (migration 0047) with {"notification_id"}.
// It sends only what a pending notifications row says, once, so the endpoint
// is safe to leave open without a shared secret: a caller who guesses an id
// can at most trigger a push the customer was already owed.

import { deliver } from "./deliver.ts";
import { readServiceAccount, sendMessage } from "./fcm.ts";
import { notificationIdFrom } from "./payload.ts";
import { restStore } from "./store.ts";

function reply(status: number, body: unknown): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return reply(405, { error: "method_not_allowed" });
  const id = notificationIdFrom(await req.json().catch(() => null));
  if (!id) return reply(400, { error: "invalid_notification_id" });

  try {
    const sa = readServiceAccount(Deno.env.get("FCM_SERVICE_ACCOUNT_JSON"));
    const store = restStore(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
    );
    return reply(200, await deliver(id, store, (m) => sendMessage(sa, m)));
  } catch (e) {
    // the row stays pending; the message never carries a secret
    console.error("send-push failed:", (e as Error).message);
    return reply(500, { error: "send_failed" });
  }
});
