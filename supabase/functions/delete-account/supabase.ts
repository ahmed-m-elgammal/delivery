// The real calls behind the function: the auth server and PostgREST, reached
// with the two keys Supabase gives every function. The service key stays inside
// the function; it never reaches a phone.

import type { Deps } from "./delete.ts";

export interface Project {
  url: string;
  anonKey: string;
  serviceKey: string;
}

export function httpDeps(project: Project, send: typeof fetch = fetch): Deps {
  const admin = {
    apikey: project.serviceKey,
    Authorization: `Bearer ${project.serviceKey}`,
  };
  return {
    async caller(jwt) {
      const res = await send(`${project.url}/auth/v1/user`, {
        headers: { apikey: project.anonKey, Authorization: `Bearer ${jwt}` },
      });
      if (!res.ok) return null;
      const body = (await res.json()) as { id?: unknown };
      return typeof body.id === "string" && body.id.length > 0 ? body.id : null;
    },
    async loginExists(uid) {
      try {
        const res = await send(`${project.url}/auth/v1/admin/users/${encodeURIComponent(uid)}`, {
          headers: admin,
        });
        // only a plain "no such user" means the login is gone; any other answer
        // must never be reported to the phone as a deletion
        return res.status !== 404;
      } catch {
        // an unreachable admin API is not evidence that a login is gone
        return true;
      }
    },
    async anonymize(jwt) {
      const res = await send(`${project.url}/rest/v1/rpc/delete_my_account`, {
        method: "POST",
        headers: {
          apikey: project.anonKey,
          Authorization: `Bearer ${jwt}`,
          "Content-Type": "application/json",
        },
        body: "{}",
      });
      if (res.ok) return null;
      const body = (await res.json().catch(() => ({}))) as { message?: unknown };
      const message = typeof body.message === "string" ? body.message : "";
      const code = refusalCode(message);
      // a failure we cannot name is not a refusal to pass on: it is a server
      // error, and the phone answers with a retry rather than a code it cannot
      // explain
      if (!code) throw new Error(`database ${res.status}`);
      return code;
    },
    async deleteLogin(uid) {
      try {
        const res = await send(`${project.url}/auth/v1/admin/users/${encodeURIComponent(uid)}`, {
          method: "DELETE",
          headers: admin,
        });
        // 404 is the login already gone - a double tap, or the phone retrying an
        // answer it never received - and the end state is the one we want
        return res.ok || res.status === 404;
      } catch {
        // an unreachable admin API is a failed delete the phone may retry
        return false;
      }
    },
  };
}

/// 'delete_my_account:active_order' and 'rider:cash_unsettled' both answer the
/// code after the colon, which is the name the app already reads. A message
/// with no code in it - "permission denied for function", an empty body - is
/// not a refusal we can name, so it is left to the caller's failure answer.
export function refusalCode(message: string): string | null {
  const at = message.lastIndexOf(":");
  if (at < 0) return null;
  const code = message.slice(at + 1).trim();
  return /^[a-z][a-z_]*$/.test(code) ? code : null;
}
