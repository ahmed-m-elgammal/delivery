// What the webhook does with a body it has already decided to trust.

import type { InboundRow } from "./envelope.ts";
import type { Store } from "./store.ts";

export interface Outcome {
  stored: number;
  decisions: { result?: string; why?: string }[];
}

/**
 * Store every SMS in the body, then ask the database what each newly stored
 * message decides, in one call rather than one per message. Rows we already
 * hold are not returned by the store, so a retried envelope matches nothing a
 * second time and cannot pay an order twice.
 *
 * A matching failure is reported, not thrown: the message is already accepted,
 * and a 500 would make the phone retry a delivery we have. The row stays in the
 * admin queue, which is where a person looks.
 */
export async function accept(rows: InboundRow[], store: Store): Promise<Outcome> {
  const ids = await store.store(rows);
  if (ids.length === 0) return { stored: 0, decisions: [] };

  try {
    return { stored: ids.length, decisions: await store.matchMany(ids) };
  } catch (e) {
    return {
      stored: ids.length,
      decisions: ids.map(() => ({ result: "error", why: (e as Error).message })),
    };
  }
}
