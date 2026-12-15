// The real calls behind invite-admin: the auth server, PostgREST on the caller's
// own session for the admin check, and the database with the service key for the
// lookups and the grant. The service key lives inside the function's own
// environment and never reaches a browser.

import type { Deps, GrantAnswer, InviteAnswer, LoginState } from "./invite.ts";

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

  /** Whether this login holds the admin role right now, on the service key. */
  async function holdsAdmin(userId: string): Promise<boolean> {
    const query = new URLSearchParams({
      select: "status",
      user_id: `eq.${userId}`,
      role: "eq.admin",
      status: "eq.approved",
    });
    try {
      const res = await send(`${base}/rest/v1/user_roles?${query}`, { headers: service });
      if (!res.ok) return false;
      const rows = (await res.json()) as unknown;
      return Array.isArray(rows) && rows.length > 0;
    } catch {
      // an unreachable database must not read as "this person is an admin"
      return false;
    }
  }

  return {
    async caller(jwt) {
      const res = await send(`${base}/auth/v1/user`, {
        headers: { apikey: anonKey, Authorization: `Bearer ${jwt}` },
      });
      if (!res.ok) return null;
      const body = (await res.json()) as { id?: unknown };
      return typeof body.id === "string" && body.id.length > 0 ? body.id : null;
    },

    // Asked on the caller's own token, not the service key: row level security
    // answers "your own roles row", and the filter asks the question is_admin()
    // asks - role admin, status approved. A 403 from the database is a no.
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
        if (!res.ok) return false;
        const rows = (await res.json()) as unknown;
        return Array.isArray(rows) && rows.length > 0;
      } catch {
        return false;
      }
    },

    async findLogin(email) {
      const query = new URLSearchParams({
        select: "id,display_name,email",
        email: `eq.${email}`,
        deleted_at: "is.null",
        // the same order the SQL path uses: two logins on one address must not
        // name one row here and another in grant_admin_by_email
        order: "created_at.asc",
        limit: "1",
      });
      try {
        const res = await send(`${base}/rest/v1/users?${query}`, { headers: service });
        if (!res.ok) return null;
        const rows = (await res.json()) as { id?: unknown; display_name?: unknown }[];
        const row = Array.isArray(rows) ? rows[0] : undefined;
        if (!row || typeof row.id !== "string" || row.id === "") return null;
        const name = typeof row.display_name === "string" && row.display_name.trim() !== ""
          ? row.display_name
          : null;
        return { userId: row.id, name };
      } catch {
        return null;
      }
    },

    isAdminUser(userId) {
      return holdsAdmin(userId);
    },

    // Read on the caller's own token: admin_login_state is admin-only, so the
    // person asking is the person the database checked.
    async loginState(jwt, userId): Promise<LoginState> {
      const never: LoginState = { createdAt: null, neverSignedIn: false };
      try {
        const res = await send(`${base}/rest/v1/rpc/admin_login_state`, {
          method: "POST",
          headers: {
            apikey: anonKey,
            Authorization: `Bearer ${jwt}`,
            "Content-Type": "application/json",
          },
          body: JSON.stringify({ p_user_id: userId }),
        });
        if (!res.ok) return never;
        const row = (await res.json()) as {
          created_at?: unknown;
          email_confirmed_at?: unknown;
          last_sign_in_at?: unknown;
        };
        const text = (value: unknown) => (typeof value === "string" && value !== "" ? value : null);
        // a login that has neither a confirmation nor a sign-in has never been used
        const neverSignedIn = text(row.email_confirmed_at) === null &&
          text(row.last_sign_in_at) === null;
        return { createdAt: text(row.created_at), neverSignedIn };
      } catch {
        // an unreachable database must not read as "this login was never used",
        // which would block a real invite: the check fails open on purpose here
        // and the second step still requires the admin to name the account
        return never;
      }
    },

    async invite(email): Promise<InviteAnswer> {
      try {
        const res = await send(`${base}/auth/v1/invite`, {
          method: "POST",
          headers: { ...service, "Content-Type": "application/json" },
          body: JSON.stringify({ email }),
        });
        if (res.ok) {
          // the id is the whole point: the grant is keyed by it, not by address
          const body = (await res.json()) as { id?: unknown };
          const userId = typeof body.id === "string" ? body.id : "";
          return userId === ""
            ? { state: "failed", cause: "invite answered with no id" }
            : { state: "invited", userId };
        }
        // GoTrue names its refusals in the body, so read the code as well as the
        // status: 422 covers both "already registered" and a mailer refusal, and
        // the admin's screen says something different for each.
        const body = (await res.json().catch(() => ({}))) as { code?: unknown };
        const code = typeof body.code === "string" ? body.code : "";
        if (code === "over_email_send_rate_limit" || res.status === 429) {
          return { state: "rate_limited" };
        }
        if (code === "email_address_not_authorized") return { state: "address_not_authorized" };
        if (code === "email_exists" || res.status === 422 || res.status === 409) {
          return { state: "exists" };
        }
        return { state: "failed", cause: `invite answered ${res.status} ${code}`.trim() };
      } catch (e) {
        return { state: "failed", cause: `invite threw: ${(e as Error).message}` };
      }
    },

    async grant(userId, decidedBy): Promise<GrantAnswer> {
      try {
        const res = await send(`${base}/rest/v1/rpc/grant_admin`, {
          method: "POST",
          headers: { ...service, "Content-Type": "application/json" },
          body: JSON.stringify({ p_user_id: userId, p_decided_by: decidedBy }),
        });
        if (!res.ok) {
          const body = (await res.json().catch(() => ({}))) as { message?: unknown };
          const message = typeof body.message === "string" ? body.message : "";
          if (message.includes("grant_admin:not_admin")) return { ok: false, code: "not_admin" };
          return {
            ok: false,
            code: message.includes("grant_admin:no_login") ? "no_login" : "failed",
            cause: `grant_admin answered ${res.status}: ${message || "no message"}`,
          };
        }
        const row = (await res.json()) as { status?: unknown; already_admin?: unknown };
        const status = typeof row.status === "string" ? row.status : "";
        if (status === "") {
          return { ok: false, code: "failed", cause: "grant_admin answered with no status" };
        }
        return { ok: true, status, alreadyAdmin: row.already_admin === true };
      } catch (e) {
        return { ok: false, code: "failed", cause: `grant_admin threw: ${(e as Error).message}` };
      }
    },
  };
}
