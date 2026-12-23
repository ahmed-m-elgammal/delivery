// The row this function reads and writes, through the project's REST API with
// the service role key Supabase gives every function.

import type { SmsRow } from "./gateway.ts";

export interface Store {
  row(id: string): Promise<SmsRow | null>;
  /** Take the row for sending. False when somebody else already has it. */
  claim(id: string): Promise<boolean>;
  /**
   * Record what the send did, on the attempt that did it: the row must still be
   * 'sending' and still be this attempt (0279). An attempt that finishes late -
   * after the sweep took the claim back, or after an admin's retry - writes
   * nothing, instead of putting its id over the send that replaced it.
   */
  finish(
    id: string,
    state: "sent" | "failed",
    patch: Record<string, unknown>,
    attempt: number,
  ): Promise<void>;
}

export function restStore(url: string, serviceKey: string): Store {
  const headers = {
    apikey: serviceKey,
    Authorization: `Bearer ${serviceKey}`,
    "Content-Type": "application/json",
  };
  const rest = (path: string, init: RequestInit = {}) =>
    fetch(`${url}/rest/v1/${path}`, { ...init, headers: { ...headers, ...init.headers } });
  const ok = (res: Response) => {
    if (!res.ok) throw new Error(`database ${res.status}`);
    return res;
  };

  return {
    async row(id) {
      const res = await ok(
        await rest(
          `wallet_payment_sms?id=eq.${id}&select=id,phone,order_code,amount_piasters,attempts,sim_number,send_attempt`,
        ),
      );
      const rows = (await res.json()) as SmsRow[];
      return rows[0] ?? null;
    },
    async claim(id) {
      // the state filter is the lock: only one caller can move pending -> sending
      const res = await ok(
        await rest(`wallet_payment_sms?id=eq.${id}&state=eq.pending`, {
          method: "PATCH",
          headers: { Prefer: "return=representation" },
          body: JSON.stringify({ state: "sending" }),
        }),
      );
      const rows = (await res.json()) as { id: string }[];
      return rows.length > 0;
    },
    async finish(id, state, patch, attempt) {
      await ok(
        await rest(`wallet_payment_sms?id=eq.${id}&state=eq.sending&send_attempt=eq.${attempt}`, {
          method: "PATCH",
          body: JSON.stringify({ state, ...patch }),
        }),
      );
    },
  };
}
