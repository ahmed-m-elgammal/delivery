// The rows this function writes and the decision it asks for, through the
// project's REST API with the service role key Supabase gives every function.
// The key stays inside the function; it never reaches a client.

import type { InboundRow } from "./envelope.ts";

export interface Store {
  /** Insert the rows, ignoring ones we already hold. Returns the ids we now hold. */
  store(rows: InboundRow[]): Promise<string[]>;
  /** Ask the database to decide whether one stored message pays an order. */
  match(id: string): Promise<{ result?: string; why?: string }>;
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
      const res = await ok(
        await fetch(`${url}/rest/v1/inbound_wallet_messages?select=id`, {
          method: "POST",
          headers: { ...headers, Prefer: "resolution=ignore-duplicates,return=representation" },
          body: JSON.stringify(rows),
        }),
      );
      const stored = (await res.json()) as { id: string }[];
      return stored.map((r) => r.id);
    },
    async match(id) {
      const res = await ok(
        await fetch(`${url}/rest/v1/rpc/match_wallet_message`, {
          method: "POST",
          headers,
          body: JSON.stringify({ p_message_id: id }),
        }),
      );
      return (await res.json()) as { result?: string; why?: string };
    },
  };
}
