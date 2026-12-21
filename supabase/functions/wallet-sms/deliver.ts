// Send one queued "your money arrived" SMS.

import { sendRequest, type SendResult, type SmsRow } from "./gateway.ts";
import type { Store } from "./store.ts";

export type Sender = (row: SmsRow) => Promise<SendResult>;

export interface Outcome {
  result: "sent" | "failed" | "skipped";
}

/**
 * A row that is not pending is skipped, so a second call for the same id cannot
 * text the customer twice: the claim is a conditional update, and only the
 * caller that wins it sends. A failed send is recorded and left for the sweep,
 * which retries it while attempts remain.
 */
export async function deliver(id: string, store: Store, send: Sender): Promise<Outcome> {
  const row = await store.row(id);
  if (!row || !row.phone) return { result: "skipped" };
  if (!(await store.claim(id))) return { result: "skipped" };

  const request = sendRequest(row);
  const res = await send(row);
  if (res.ok) {
    await store.finish(id, "sent", {
      sent_at: new Date().toISOString(),
      body: request.text,
      gateway_message_id: request.id,
      gateway_state: String(res.status),
      last_error: null,
    });
    return { result: "sent" };
  }
  await store.finish(id, "failed", {
    body: request.text,
    gateway_message_id: request.id,
    gateway_state: String(res.status),
    last_error: res.body.slice(0, 300),
  });
  return { result: "failed" };
}
