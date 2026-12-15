// The real calls behind invite-admin: the auth server, PostgREST on the caller's
// own session for the admin check, and the database with the service key for the
// grant. The service key lives inside the function's own environment and never
// reaches a browser.

import type { Deps, GrantAnswer } from "./invite.ts";

export interface Project {
  url: string;
  anonKey: string;
  serviceKey: string;
}

export function httpDeps(project: Project, send: typeof fetch = fetch): Deps {
  const base = project.url.replace(/\/$/, "");
  const service = {
    apikey: project.serviceKey,
    Authorization: `Bearer ${project.serviceKey}`,
  };
  return {
    async caller(jwt) {
      const res = await send(`${base}/auth/v1/user`, {
        headers: { apikey: project.anonKey, Authorization: `Bearer ${jwt}` },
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
          headers: { apikey: project.anonKey, Authorization: `Bearer ${jwt}` },
        });
        if (!res.ok) return false;
        const rows = (await res.json()) as unknown;
        return Array.isArray(rows) && rows.length > 0;
      } catch {
        // an unreachable database must not read as "this person is an admin"
        return false;
      }
    },

    async invite(email) {
      try {
        const res = await send(`${base}/auth/v1/invite`, {
          method: "POST",
          headers: { ...service, "Content-Type": "application/json" },
          body: JSON.stringify({ email }),
        });
        if (res.ok) return "invited";
        // 422 is GoTrue's "this address already has a login" (email_exists).
        // Anything else - a rate limit, a broken mailer - is a real failure and
        // must not be reported to the admin as a sent invite.
        if (res.status === 422 || res.status === 409) return "exists";
        return "failed";
      } catch {
        return "failed";
      }
    },

    async grant(email, decidedBy): Promise<GrantAnswer> {
      try {
        const res = await send(`${base}/rest/v1/rpc/grant_admin`, {
          method: "POST",
          headers: { ...service, "Content-Type": "application/json" },
          body: JSON.stringify({ p_email: email, p_decided_by: decidedBy }),
        });
        if (!res.ok) {
          const body = (await res.json().catch(() => ({}))) as { message?: unknown };
          const message = typeof body.message === "string" ? body.message : "";
          return {
            ok: false,
            code: message.includes("grant_admin:no_login") ? "no_login" : "failed",
          };
        }
        const row = (await res.json()) as { user_id?: unknown; status?: unknown };
        const userId = typeof row.user_id === "string" ? row.user_id : "";
        const status = typeof row.status === "string" ? row.status : "";
        if (userId === "") return { ok: false, code: "failed" };
        return { ok: true, userId, status };
      } catch {
        return { ok: false, code: "failed" };
      }
    },
  };
}
