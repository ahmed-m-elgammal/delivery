// The real calls behind remove-vendor: the auth server and PostgREST on the
// caller's own session for the admin check and the removal, and the auth admin
// API plus PostgREST on the service key for the login itself. The service key
// lives inside the function's own environment and never reaches a browser.

import type { Deps, LoginFacts, ShopAnswer } from "./remove.ts";

export interface Project {
  url: string;
  anonKey: string;
  serviceKey: string;
}

/** The database's own words for each refusal admin_remove_vendor raises. */
function refusalCode(message: string): ShopAnswer & { ok: false } {
  if (message.includes("vendor:has_orders")) return { ok: false, code: "has_orders" };
  if (message.includes("vendor:has_promos")) return { ok: false, code: "has_promos" };
  if (message.includes("vendor:has_riders")) return { ok: false, code: "has_riders" };
  if (message.includes("vendor:not_found")) return { ok: false, code: "no_vendor" };
  if (message.includes("admin only")) return { ok: false, code: "not_admin" };
  return { ok: false, code: "failed", cause: message };
}

export function httpDeps(project: Project, send: typeof fetch = fetch): Deps {
  const base = project.url.trim().replace(/\/$/, "");
  const anonKey = project.anonKey.trim();
  const serviceKey = project.serviceKey.trim();
  const service = { apikey: serviceKey, Authorization: `Bearer ${serviceKey}` };

  /** One row from a table on the service key, or null when the read failed. */
  const one = async (table: string, query: string): Promise<Record<string, unknown> | null> => {
    try {
      const res = await send(`${base}/rest/v1/${table}?${query}`, { headers: service });
      if (!res.ok) return null;
      const rows = (await res.json()) as Record<string, unknown>[];
      return Array.isArray(rows) && rows.length > 0 ? rows[0]! : null;
    } catch {
      return null;
    }
  };

  return {
    async caller(jwt) {
      const res = await send(`${base}/auth/v1/user`, {
        headers: { apikey: anonKey, Authorization: `Bearer ${jwt}` },
      });
      // only a refused token is "nobody": anything else is the auth server not
      // answering, and it is thrown so the caller answers 502 rather than
      // telling the admin his session is bad
      if (res.status === 401 || res.status === 403) return null;
      if (!res.ok) throw new Error(`the user read answered ${res.status}`);
      const body = (await res.json()) as { id?: unknown };
      return typeof body.id === "string" && body.id.length > 0 ? body.id : null;
    },

    // on the caller's own token, the question is_admin() asks
    async isAdmin(jwt, uid) {
      const query = new URLSearchParams({
        select: "status",
        user_id: `eq.${uid}`,
        role: "eq.admin",
        status: "eq.approved",
      });
      try {
        const res = await send(`${base}/rest/v1/user_roles?${query}`, {
          headers: { apikey: anonKey, Authorization: `Bearer ${jwt}` },
        });
        if (res.status === 401 || res.status === 403) return false;
        if (!res.ok) return "error";
        const rows = (await res.json()) as unknown;
        return Array.isArray(rows) && rows.length > 0;
      } catch {
        return "error";
      }
    },

    // the caller's token again: admin_remove_vendor re-checks the role itself
    async removeShop(jwt, vendorId) {
      try {
        const res = await send(`${base}/rest/v1/rpc/admin_remove_vendor`, {
          method: "POST",
          headers: {
            apikey: anonKey,
            Authorization: `Bearer ${jwt}`,
            "Content-Type": "application/json",
          },
          body: JSON.stringify({ p_vendor_id: vendorId }),
        });
        const body = (await res.json().catch(() => ({}))) as {
          message?: unknown;
          code?: unknown;
          login_user_ids?: unknown;
        };
        if (res.ok) {
          const ids = Array.isArray(body.login_user_ids)
            ? body.login_user_ids.filter((id): id is string => typeof id === "string")
            : [];
          return { ok: true, logins: ids };
        }
        const message = typeof body.message === "string" ? body.message : "";
        if (body.code === "42501") return { ok: false, code: "not_admin" };
        return refusalCode(message);
      } catch (e) {
        return { ok: false, code: "failed", cause: `the removal threw: ${(e as Error).message}` };
      }
    },

    // Everything this login is, read before it is deleted. A read that fails
    // answers null, and a null login is left alone.
    async loginFacts(userId): Promise<LoginFacts | null> {
      const person = await one(
        "users",
        new URLSearchParams({ select: "email", id: `eq.${userId}`, limit: "1" }).toString(),
      );
      if (!person) return null;
      const shop = await one(
        "vendor_staff",
        new URLSearchParams({ select: "vendor_id", user_id: `eq.${userId}`, limit: "1" })
          .toString(),
      );
      const admin = await one(
        "user_roles",
        new URLSearchParams({
          select: "role",
          user_id: `eq.${userId}`,
          role: "eq.admin",
          limit: "1",
        }).toString(),
      );
      const rider = await one(
        "riders",
        new URLSearchParams({ select: "user_id", user_id: `eq.${userId}`, limit: "1" }).toString(),
      );
      const order = await one(
        "orders",
        new URLSearchParams({ select: "id", customer_id: `eq.${userId}`, limit: "1" }).toString(),
      );
      return {
        email: typeof person.email === "string" ? person.email : null,
        ownsShop: shop !== null,
        isAdmin: admin !== null,
        isRider: rider !== null,
        hasOrders: order !== null,
      };
    },

    async deleteLogin(userId) {
      try {
        const res = await send(`${base}/auth/v1/admin/users/${userId}`, {
          method: "DELETE",
          headers: service,
        });
        return res.ok;
      } catch {
        return false;
      }
    },
  };
}
