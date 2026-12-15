// Shared fakes for the invite-admin tests: two files, one set of doubles, so
// neither file needs its own copy (and neither goes over the line cap).
import type { Deps } from "./invite.ts";

export const ADMIN = "a1d00000-0000-4000-8000-000000000001";
export const NEW_LOGIN = "a1d00000-0000-4000-8000-000000000002";
export const EXISTING = "a1d00000-0000-4000-8000-000000000003";

export interface Log {
  calls: string[];
}

export function fakeDeps(options: {
  caller?: string | null;
  admin?: boolean;
  existing?: { userId: string; name: string | null } | null;
  existingIsAdmin?: boolean;
  /** True when the login that holds the address was never confirmed or used. */
  neverSignedIn?: boolean;
  invite?: Awaited<ReturnType<Deps["invite"]>>;
  grant?: Awaited<ReturnType<Deps["grant"]>>;
}): { deps: Deps; log: Log } {
  const log: Log = { calls: [] };
  const deps: Deps = {
    caller: () => {
      log.calls.push("caller");
      return Promise.resolve(options.caller === undefined ? ADMIN : options.caller);
    },
    isAdmin: (_jwt, uid) => {
      log.calls.push(`isAdmin:${uid}`);
      return Promise.resolve(options.admin ?? true);
    },
    findLogin: (email) => {
      log.calls.push(`findLogin:${email}`);
      return Promise.resolve(options.existing ?? null);
    },
    isAdminUser: (userId) => {
      log.calls.push(`isAdminUser:${userId}`);
      return Promise.resolve(options.existingIsAdmin ?? false);
    },
    loginState: (_jwt, userId) => {
      log.calls.push(`loginState:${userId}`);
      return Promise.resolve({
        createdAt: "2026-12-01T09:00:00.000Z",
        neverSignedIn: options.neverSignedIn ?? false,
      });
    },
    invite: (email) => {
      log.calls.push(`invite:${email}`);
      return Promise.resolve(options.invite ?? { state: "invited", userId: NEW_LOGIN });
    },
    grant: (userId, by) => {
      log.calls.push(`grant:${userId}:${by}`);
      return Promise.resolve(
        options.grant ?? { ok: true, status: "approved", alreadyAdmin: false },
      );
    },
  };
  return { deps, log };
}

export function request(
  init: { method?: string; token?: string | null; body?: unknown } = {},
): Request {
  const headers: Record<string, string> = { "Content-Type": "application/json" };
  const token = init.token === undefined ? "good-token" : init.token;
  if (token !== null) headers.Authorization = `Bearer ${token}`;
  const method = init.method ?? "POST";
  return new Request("https://example.test/functions/v1/invite-admin", {
    method,
    headers,
    body: method === "GET" || method === "OPTIONS"
      ? undefined
      : JSON.stringify(init.body ?? { email: "new@marketak.test" }),
  });
}
