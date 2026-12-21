// wallet-sms: one "your money arrived, your order is paid" message to the
// customer, and nothing to the shops.
//
// The database queues the row the moment a payment is confirmed (0243) and the
// sweep calls this function with {"sms_id"}. Everything here is guarded the way
// send-push is: a missing secret answers an error the sweep leaves pending, and
// a row that is not pending is skipped, so a repeated call never texts twice.

import { deliver } from "./deliver.ts";
import { send, sendRequest } from "./gateway.ts";
import { restStore } from "./store.ts";

function reply(status: number, body: unknown): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

function smsIdFrom(body: unknown): string | null {
  const value = (body as { sms_id?: unknown } | null)?.sms_id;
  return typeof value === "string" && value.length > 0 ? value : null;
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return reply(405, { error: "method_not_allowed" });
  const id = smsIdFrom(await req.json().catch(() => null));
  if (!id) return reply(400, { error: "invalid_sms_id" });

  const base = Deno.env.get("SMS_GATEWAY_URL") ?? "";
  const username = Deno.env.get("SMS_GATEWAY_USERNAME") ?? "";
  const password = Deno.env.get("SMS_GATEWAY_PASSWORD") ?? "";
  if (!base || !username || !password) {
    // the row stays pending: the sweep retries it when the secrets are set
    return reply(503, { error: "gateway_not_configured" });
  }
  const deviceId = Deno.env.get("SMS_GATEWAY_DEVICE_ID") ?? undefined;

  try {
    const store = restStore(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
    );
    return reply(
      200,
      await deliver(id, store, (row) => send(base, username, password, sendRequest(row), deviceId)),
    );
  } catch (e) {
    console.error("wallet-sms failed:", (e as Error).message);
    return reply(500, { error: "send_failed" });
  }
});
