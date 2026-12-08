// The rows the function reads and writes, through the project's REST API with
// the service role key Supabase gives every function. The key stays inside the
// function; it never reaches a client.

import type { PendingNotification } from "./payload.ts";

export interface Store {
  notification(id: string): Promise<PendingNotification | null>;
  tokens(userId: string): Promise<string[]>;
  dropToken(token: string): Promise<void>;
  finish(id: string, state: "sent" | "failed"): Promise<void>;
}

export function restStore(url: string, serviceKey: string): Store {
  const headers = {
    apikey: serviceKey,
    Authorization: `Bearer ${serviceKey}`,
    "Content-Type": "application/json",
  };
  const rest = (path: string, init: RequestInit = {}) =>
    fetch(`${url}/rest/v1/${path}`, {
      ...init,
      headers: { ...headers, ...init.headers },
    });
  const ok = (res: Response) => {
    if (!res.ok) throw new Error(`database ${res.status}`);
    return res;
  };

  return {
    async notification(id) {
      const res = await ok(
        await rest(
          `notifications?id=eq.${id}&select=id,user_id,order_id,part_id,status_code,text_key,type,delivery_state`,
        ),
      );
      const rows = await res.json() as PendingNotification[];
      return rows[0] ?? null;
    },
    async tokens(userId) {
      const res = await ok(
        await rest(
          `device_tokens?user_id=eq.${userId}&select=fcm_token`,
        ),
      );
      const rows = await res.json() as { fcm_token: string }[];
      return rows.map((r) => r.fcm_token);
    },
    async dropToken(token) {
      await ok(
        await rest(
          `device_tokens?fcm_token=eq.${encodeURIComponent(token)}`,
          { method: "DELETE" },
        ),
      );
    },
    async finish(id, state) {
      const patch = state === "sent"
        ? { delivery_state: state, sent_at: new Date().toISOString() }
        : { delivery_state: state };
      await ok(
        await rest(`notifications?id=eq.${id}&delivery_state=eq.pending`, {
          method: "PATCH",
          body: JSON.stringify(patch),
        }),
      );
    },
  };
}
