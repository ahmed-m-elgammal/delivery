// The rows the function reads and writes, through the project's REST API with
// the service role key Supabase gives every function. The key stays inside the
// function; it never reaches a client.

import type { Dispatch, PendingAnnouncement, PendingNotification, Target } from "./payload.ts";

export interface Store {
  notification(id: string): Promise<PendingNotification | null>;
  tokens(userId: string): Promise<string[]>;
  dropToken(token: string): Promise<void>;
  finish(id: string, state: "sent" | "failed"): Promise<void>;
  dispatch(id: string): Promise<Dispatch | null>;
  announcement(id: string): Promise<PendingAnnouncement | null>;
  /** True only for the call that claimed the dispatch; a repeat is false. */
  startDispatch(id: string): Promise<boolean>;
  finishDispatch(id: string, result: DispatchResult): Promise<void>;
  poolTargets(orderId: string): Promise<Target[]>;
  announcementTargets(): Promise<Target[]>;
}

export interface DispatchResult {
  state: "sent" | "failed" | "skipped";
  targets: number;
  sent: number;
  dropped: number;
  failed: number;
  note?: string;
}

const NOTIFICATION_SELECT =
  "id,user_id,order_id,part_id,status_code,text_key,type,delivery_state";
const DISPATCH_SELECT =
  "id,kind,type,order_id,part_id,announcement_id,state,started_at";
const ANNOUNCEMENT_SELECT =
  "id,title_ar,title_en,body_ar,body_en,image_url,canceled_at";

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
          `notifications?id=eq.${id}&select=${NOTIFICATION_SELECT}`,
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
    async dispatch(id) {
      const res = await ok(
        await rest(
          `push_dispatches?id=eq.${id}&select=${DISPATCH_SELECT}`,
        ),
      );
      const rows = await res.json() as Dispatch[];
      return rows[0] ?? null;
    },
    async announcement(id) {
      const res = await ok(
        await rest(
          `announcements?id=eq.${id}&select=${ANNOUNCEMENT_SELECT}`,
        ),
      );
      const rows = await res.json() as PendingAnnouncement[];
      return rows[0] ?? null;
    },
    async startDispatch(id) {
      const res = await ok(
        await rest(
          `push_dispatches?id=eq.${id}&state=eq.pending&started_at=is.null`,
          {
            method: "PATCH",
            headers: { Prefer: "return=representation" },
            body: JSON.stringify({ started_at: new Date().toISOString() }),
          },
        ),
      );
      const rows = await res.json() as unknown[];
      return rows.length > 0;
    },
    async finishDispatch(id, result) {
      await ok(
        await rest(`push_dispatches?id=eq.${id}`, {
          method: "PATCH",
          body: JSON.stringify({
            state: result.state,
            target_count: result.targets,
            sent_count: result.sent,
            dropped_count: result.dropped,
            failed_count: result.failed,
            finished_at: new Date().toISOString(),
            ...(result.note ? { note: result.note } : {}),
          }),
        }),
      );
    },
    async poolTargets(orderId) {
      const res = await ok(
        await rest(`rpc/pool_push_targets`, {
          method: "POST",
          body: JSON.stringify({ p_order_id: orderId }),
        }),
      );
      const rows = await res.json() as { fcm_token: string; locale: string }[];
      return rows.map((r) => ({ token: r.fcm_token, locale: r.locale }));
    },
    async announcementTargets() {
      const res = await ok(
        await rest(`device_tokens?select=fcm_token,locale`),
      );
      const rows = await res.json() as { fcm_token: string; locale: string | null }[];
      return rows.map((r) => ({ token: r.fcm_token, locale: r.locale ?? "ar" }));
    },
  };
}
