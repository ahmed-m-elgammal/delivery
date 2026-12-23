// What the webhook does with a body it has already decided to trust.

import type { DeliveryRow, InboundRow } from "./envelope.ts";
import type { Store } from "./store.ts";

export interface Outcome {
  stored: number;
  reported: number;
  decisions: { result?: string; why?: string }[];
}

/**
 * Store the phone's delivery reports, then every SMS in the body, then ask the
 * database what each newly stored message decides, in one call rather than one
 * per message. Rows we already hold are not returned by the store, so a retried
 * envelope matches nothing a second time and cannot pay an order twice.
 *
 * A report is stored first and its failure is not swallowed: the phone retries
 * a body that was not answered 2xx, and a delivery report carries no money, so
 * the retry costs nothing. A body carrying an incoming SMS carries no report,
 * so a report that cannot be stored can never stand between a payment and the
 * ledger.
 *
 * A matching failure is reported, not thrown: the message is already accepted,
 * and a 500 would make the phone retry a delivery we have. The row stays in the
 * admin queue, which is where a person looks.
 */
export async function accept(
  rows: InboundRow[],
  reports: DeliveryRow[],
  store: Store,
): Promise<Outcome> {
  const reported = await store.report(reports);
  const ids = await store.store(rows);
  if (ids.length === 0) return { stored: 0, reported, decisions: [] };

  try {
    return { stored: ids.length, reported, decisions: await store.matchMany(ids) };
  } catch (e) {
    return {
      stored: ids.length,
      reported,
      decisions: ids.map(() => ({ result: "error", why: (e as Error).message })),
    };
  }
}
