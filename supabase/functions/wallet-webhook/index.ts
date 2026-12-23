// wallet-webhook: the phone's incoming SMS, verified and stored.
//
// The gateway posts here (cloud mode, because Supabase cannot reach a phone on
// a shop network) with X-Signature and X-Timestamp. Unsigned, stale or wrongly
// signed requests are refused before anything is written; a good one is stored
// with its parsed fields and answered 200 straight away, because the gateway
// retries anything that is not a 2xx within 30 seconds and we would rather not
// be retried at all.
//
// Two facts this handler depends on, both from the gateway's own docs:
// the signature covers the raw body followed by the timestamp, so the body is
// read as text once and verified before it is parsed; and the envelope is
// reused verbatim across retries, so the store inserts with ignore-duplicates
// on (deviceId, messageId) and a retry is a no-op.

import { accept } from "./deliver.ts";
import { toDeliveryRows, toInboundRows } from "./envelope.ts";
import { signatureProblem } from "./signature.ts";
import { restStore } from "./store.ts";

function reply(status: number, body: unknown): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return reply(405, { error: "method_not_allowed" });

  const body = await req.text();
  const problem = await signatureProblem(
    Deno.env.get("WALLET_WEBHOOK_SECRET") ?? "",
    body,
    {
      signature: req.headers.get("X-Signature"),
      timestamp: req.headers.get("X-Timestamp"),
    },
  );
  if (problem) return reply(problem === "stale" ? 408 : 401, { error: problem });

  let parsed: unknown;
  try {
    parsed = JSON.parse(body);
  } catch {
    return reply(400, { error: "invalid_json" });
  }

  const rows = toInboundRows(parsed);
  const reports = toDeliveryRows(parsed);
  // a ping, or a batch of nothing we understand: accept it and store nothing,
  // so the phone stops retrying
  if (rows.length === 0 && reports.length === 0) return reply(200, { stored: 0 });

  try {
    const store = restStore(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
    );
    return reply(200, await accept(rows, reports, store));
  } catch (e) {
    // nothing was stored: let the phone retry, which it will do for two days
    console.error("wallet-webhook failed:", (e as Error).message);
    return reply(500, { error: "store_failed" });
  }
});
