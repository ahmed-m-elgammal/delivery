// The real calls behind reset-vendor-password: the auth server, PostgREST on the
// caller's own session for the admin check and the audit row, and the database
// and the auth admin API on the service key for everything else. The service key
// lives inside the function's own environment and never reaches a browser.

import type { AdminAnswer, Deps, OwnerAnswer, RecordAnswer, SetAnswer } from "./reset.ts";

export interface Project {
  url: string;
  anonKey: string;
  serviceKey: string;
}

export function httpDeps(project: Project, send: typeof fetch = fetch): Deps {
  // Trimmed before they reach a header: a stray space in a secret makes the
  // Headers constructor throw, and that surfaces as a mystery failure on the
  // first call that needs a header rather than as anything about the value.
  const base = project.url.trim().replace(/\/$/, "");
  const anonKey = project.anonKey.trim();
  const serviceKey = project.serviceKey.trim();
  const service = {
    apikey: serviceKey,
    Authorization: `Bearer ${serviceKey}`,
  };

  return {
    async caller(jwt) {
      const res = await send(`${base}/auth/v1/user`, {
        headers: { apikey: anonKey, Authorization: `Bearer ${jwt}` },
      });
      // Only a refused token is "nobody". Anything else is the auth server not
      // answering, and it is thrown so the caller answers 502 rather than
      // telling the admin his session is bad.
      if (res.status === 401 || res.status === 403) return null;
      if (!res.ok) throw new Error(`the user read answered ${res.status}`);
      const body = (await res.json()) as { id?: unknown };
      return typeof body.id === "string" && body.id.length > 0 ? body.id : null;
    },

    // Asked on the caller's own token, not the service key: row level security
    // answers "your own roles row", and the filter asks the question is_admin()
    // asks - role admin, status approved. A 403 from the database is a no: the
    // row is not visible, which is the same answer the policy would give.
    //
    // Anything else that goes wrong is `error`, not `false`: a database that is
    // down must not read as "this person is not an admin", and it must not read
    // as "he is one" either.
    async isAdmin(jwt, uid): Promise<AdminAnswer> {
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

    // Two reads, and the second one is only for the sentence the screen shows: a
    // shop that is not there is its own answer, so the admin is never told a
    // shop he can see has "no owner login" when in fact it was deleted.
    async ownerOf(vendorId): Promise<OwnerAnswer> {
      const shop = new URLSearchParams({ select: "id", id: `eq.${vendorId}`, limit: "1" });
      const staff = new URLSearchParams({
        select: "user_id",
        vendor_id: `eq.${vendorId}`,
        staff_role: "eq.owner",
        limit: "1",
      });
      try {
        const vendor = await send(`${base}/rest/v1/vendors?${shop}`, { headers: service });
        if (!vendor.ok) return { state: "error" };
        const shops = (await vendor.json()) as unknown;
        if (!Array.isArray(shops) || shops.length === 0) return { state: "no_vendor" };

        const res = await send(`${base}/rest/v1/vendor_staff?${staff}`, { headers: service });
        if (!res.ok) return { state: "error" };
        const rows = (await res.json()) as { user_id?: unknown }[];
        const row = Array.isArray(rows) ? rows[0] : undefined;
        if (!row || typeof row.user_id !== "string") return { state: "none" };
        // The address is only for the sentence the screen shows, so a missing
        // one is not a reason to refuse the reset.
        const who = new URLSearchParams({ select: "email", id: `eq.${row.user_id}`, limit: "1" });
        const person = await send(`${base}/rest/v1/users?${who}`, { headers: service });
        if (!person.ok) return { state: "owner", userId: row.user_id, email: null };
        const people = (await person.json()) as { email?: unknown }[];
        const email = Array.isArray(people) && typeof people[0]?.email === "string"
          ? people[0].email
          : null;
        return { state: "owner", userId: row.user_id, email };
      } catch {
        return { state: "error" };
      }
    },

    // The admin API's update on one login. The body carries the password and is
    // never logged, here or anywhere; nothing else about the account is sent, so
    // the address, the confirmation and the metadata stay exactly as they are.
    // A 404 is the login being gone (a deleted account), which the screen words
    // apart from a reset that failed.
    async setPassword(userId, password): Promise<SetAnswer> {
      try {
        const res = await send(`${base}/auth/v1/admin/users/${userId}`, {
          method: "PUT",
          headers: { ...service, "Content-Type": "application/json" },
          body: JSON.stringify({ password }),
        });
        if (res.ok) return { ok: true };
        if (res.status === 404) return { ok: false, code: "gone" };
        const body = (await res.json().catch(() => ({}))) as {
          code?: unknown;
          error_code?: unknown;
        };
        const code = typeof body.code === "string"
          ? body.code
          : typeof body.error_code === "string"
          ? body.error_code
          : "";
        return {
          ok: false,
          code: "failed",
          cause: `the admin update answered ${res.status} ${code}`.trim(),
        };
      } catch (e) {
        return {
          ok: false,
          code: "failed",
          cause: `the admin update threw: ${(e as Error).message}`,
        };
      }
    },

    // On the caller's token: admin_record_vendor_password_reset (0239) re-checks
    // the admin role and that the login is that shop's owner at write time, so
    // the row is written by the admin's own session and the function's service
    // key is not what authorises it.
    async recordReset(jwt, vendorId, userId): Promise<RecordAnswer> {
      try {
        const res = await send(`${base}/rest/v1/rpc/admin_record_vendor_password_reset`, {
          method: "POST",
          headers: {
            apikey: anonKey,
            Authorization: `Bearer ${jwt}`,
            "Content-Type": "application/json",
          },
          body: JSON.stringify({ p_vendor_id: vendorId, p_user_id: userId }),
        });
        if (res.ok) return { ok: true };
        const body = (await res.json().catch(() => ({}))) as { message?: unknown; code?: unknown };
        const message = typeof body.message === "string" ? body.message : "";
        if (message.includes("admin only") || body.code === "42501") {
          return { ok: false, code: "not_admin" };
        }
        if (message.includes("vendor:not_owner")) return { ok: false, code: "no_owner" };
        if (message.includes("vendor:not_found")) return { ok: false, code: "no_vendor" };
        return {
          ok: false,
          code: "failed",
          cause: `admin_record_vendor_password_reset answered ${res.status}: ${
            message || "no message"
          }`,
        };
      } catch (e) {
        return {
          ok: false,
          code: "failed",
          cause: `the record call threw: ${(e as Error).message}`,
        };
      }
    },
  };
}
