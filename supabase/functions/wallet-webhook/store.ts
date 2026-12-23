// The rows this function writes and the decision it asks for, through the
// project's REST API with the service role key Supabase gives every function.
// The key stays inside the function; it never reaches a client.

import type { DeliveryRow, InboundRow } from "./envelope.ts";

export interface Store {
  /** Insert the rows, ignoring ones we already hold. Returns the ids we now hold. */
  store(rows: InboundRow[]): Promise<string[]>;
  /** Insert the phone's delivery reports, ignoring ones we already hold. */
  report(rows: DeliveryRow[]): Promise<number>;
  /** Ask the database what every newly stored message decides, in one call. */
  matchMany(ids: string[]): Promise<{ result?: string; why?: string }[]>;
}

export function restStore(url: string, serviceKey: string): Store {
  const headers = {
    apikey: serviceKey,
    Authorization: `Bearer ${serviceKey}`,
    "Content-Type": "application/json",
  };
  const ok = (res: Response) => {
    if (!res.ok) throw new Error(`database ${res.status}`);
    return res;
  };

  return {
    async store(rows) {
      if (rows.length === 0) return [];
      const post = (batch: InboundRow[]) =>
        fetch(`${url}/rest/v1/inbound_wallet_messages?select=id`, {
          method: "POST",
          headers: { ...headers, Prefer: "resolution=ignore-duplicates,return=representation" },
          body: JSON.stringify(batch),
        });

      const res = await post(rows);
      if (res.ok) return ((await res.json()) as { id: string }[]).map((r) => r.id);

      // One row the table refuses must not cost us the rest of the batch, and it
      // must not make the phone retry a message that can never be stored. So a
      // refused batch is retried one row at a time, and a row that still fails
      // is logged and dropped: the phone gets its 200, and the message is
      // reported here rather than by a two-day retry loop.
      const stored: string[] = [];
      for (const row of rows) {
        const one = await post([row]);
        if (one.ok) {
          stored.push(...((await one.json()) as { id: string }[]).map((r) => r.id));
        } else {
          console.error(
            "wallet-webhook: row refused by the database",
            row.message_id,
            one.status,
            (await one.text()).slice(0, 300),
          );
        }
      }
      return stored;
    },
    async report(rows) {
      if (rows.length === 0) return 0;
      // (deviceId, messageId, event) is unique, so a retried report is the same
      // row and the database ignores it rather than storing it twice
      const res = await ok(
        await fetch(`${url}/rest/v1/wallet_payment_sms_events?select=id`, {
          method: "POST",
          headers: { ...headers, Prefer: "resolution=ignore-duplicates,return=representation" },
          body: JSON.stringify(rows),
        }),
      );
      return ((await res.json()) as { id: string }[]).length;
    },
    async matchMany(ids) {
      if (ids.length === 0) return [];
      const res = await ok(
        await fetch(`${url}/rest/v1/rpc/match_wallet_messages`, {
          method: "POST",
          headers,
          body: JSON.stringify({ p_ids: ids }),
        }),
      );
      const body = (await res.json()) as { decisions?: { result?: string; why?: string }[] };
      return body.decisions ?? [];
    },
  };
}
