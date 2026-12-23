// The real calls behind create-vendor-login: the auth server, PostgREST on the
// caller's own session for the admin check and the link, and the database and
// the auth admin API on the service key for everything else. The service key
// lives inside the function's own environment and never reaches a browser.

import type { CreateAnswer, Deps, LinkAnswer, OwnerAnswer, VendorFacts } from "./login.ts";

export interface Project {
  url: string;
  anonKey: string;
  serviceKey: string;
}

/**
 * The auth server's own words for "that address already has a login", and only
 * those two. A 422 covers more than a taken address - a weak password, a rate
 * limit, a mailer refusal - so the status alone is not the answer, and reading
 * it as one would walk past a real failure and try the next number for nothing.
 */
function alreadyRegistered(code: string): boolean {
  return code === "email_exists" || code === "user_already_exists";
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

    // The shop's own row decides the address, never a name the browser sent:
    // the two would otherwise disagree the moment a name is edited.
    async vendor(vendorId): Promise<VendorFacts | null> {
      const query = new URLSearchParams({ select: "name,slug", id: `eq.${vendorId}`, limit: "1" });
      try {
        const res = await send(`${base}/rest/v1/vendors?${query}`, { headers: service });
        if (!res.ok) return null;
        const rows = (await res.json()) as { name?: { en?: unknown }; slug?: unknown }[];
        const row = Array.isArray(rows) ? rows[0] : undefined;
        if (!row) return null;
        const en = typeof row.name?.en === "string" ? row.name.en : "";
        const slug = typeof row.slug === "string" ? row.slug : "";
        if (en.trim() === "" && slug.trim() === "") return null;
        return { nameEn: en, slug };
      } catch {
        return null;
      }
    },

    async ownerOf(vendorId): Promise<OwnerAnswer> {
      const staff = new URLSearchParams({
        select: "user_id",
        vendor_id: `eq.${vendorId}`,
        staff_role: "eq.owner",
        limit: "1",
      });
      try {
        const res = await send(`${base}/rest/v1/vendor_staff?${staff}`, { headers: service });
        if (!res.ok) return { state: "error" };
        const rows = (await res.json()) as { user_id?: unknown }[];
        const row = Array.isArray(rows) ? rows[0] : undefined;
        if (!row || typeof row.user_id !== "string") return { state: "none" };
        // The owner is linked; the address is only for the sentence the screen
        // shows, so a missing one is not a reason to refuse.
        const who = new URLSearchParams({ select: "email", id: `eq.${row.user_id}`, limit: "1" });
        const person = await send(`${base}/rest/v1/users?${who}`, { headers: service });
        if (!person.ok) return { state: "owner", email: null };
        const people = (await person.json()) as { email?: unknown }[];
        const email = Array.isArray(people) && typeof people[0]?.email === "string"
          ? people[0].email
          : null;
        return { state: "owner", email };
      } catch {
        return { state: "error" };
      }
    },

    // The admin API with email_confirm: the login is confirmed as it is made, so
    // no confirmation mail is attempted and the project's mailer is never used.
    // A body carrying a password is never logged, here or anywhere.
    async createLogin(email, password): Promise<CreateAnswer> {
      try {
        const res = await send(`${base}/auth/v1/admin/users`, {
          method: "POST",
          headers: { ...service, "Content-Type": "application/json" },
          body: JSON.stringify({ email, password, email_confirm: true }),
        });
        const body = (await res.json().catch(() => ({}))) as { id?: unknown; code?: unknown };
        const code = typeof body.code === "string" ? body.code : "";
        if (res.ok) {
          const userId = typeof body.id === "string" ? body.id : "";
          return userId === ""
            ? { state: "failed", cause: "the admin create answered with no id" }
            : { state: "created", userId };
        }
        if (alreadyRegistered(code)) return { state: "exists" };
        return { state: "failed", cause: `the admin create answered ${res.status} ${code}`.trim() };
      } catch (e) {
        return { state: "failed", cause: `the admin create threw: ${(e as Error).message}` };
      }
    },

    // On the caller's token: admin_assign_vendor_staff_by_email re-checks the
    // admin role at write time, so the link is made by the admin's own session
    // and the function's service key is not what authorises it.
    async linkOwner(jwt, vendorId, email): Promise<LinkAnswer> {
      try {
        const res = await send(`${base}/rest/v1/rpc/admin_assign_vendor_staff_by_email`, {
          method: "POST",
          headers: {
            apikey: anonKey,
            Authorization: `Bearer ${jwt}`,
            "Content-Type": "application/json",
          },
          body: JSON.stringify({ p_vendor_id: vendorId, p_email: email, p_staff_role: "owner" }),
        });
        if (res.ok) return { ok: true };
        const body = (await res.json().catch(() => ({}))) as { message?: unknown; code?: unknown };
        const message = typeof body.message === "string" ? body.message : "";
        if (message.includes("admin only") || body.code === "42501") {
          return { ok: false, code: "not_admin" };
        }
        if (message.includes("vendor:not_found")) return { ok: false, code: "no_vendor" };
        if (message.includes("vendor:user_not_found")) return { ok: false, code: "no_login" };
        return {
          ok: false,
          code: "failed",
          cause: `admin_assign_vendor_staff_by_email answered ${res.status}: ${
            message || "no message"
          }`,
        };
      } catch (e) {
        return { ok: false, code: "failed", cause: `the link threw: ${(e as Error).message}` };
      }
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
