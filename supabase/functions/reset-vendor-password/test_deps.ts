// Shared fakes for the reset-vendor-password tests: one set of doubles, so no
// test file needs its own copy (and none of them goes over the line cap).
import type { Deps, OwnerAnswer } from "./reset.ts";

export const ADMIN = "a1d00000-0000-4000-8000-000000000001";
export const OWNER = "a1d00000-0000-4000-8000-000000000002";
export const VENDOR = "b2e00000-0000-4000-8000-000000000001";
export const EMAIL = "rokna@marketak.internal";
export const PASSWORD = "Kx7mQp2rTv9wZd4n";

export interface Log {
  calls: string[];
}

export function fakeDeps(options: {
  caller?: string | null;
  admin?: boolean;
  /** The role check itself could not be read. */
  adminError?: boolean;
  owner?: OwnerAnswer;
  /** What the auth server answers to the password change. */
  set?: Awaited<ReturnType<Deps["setPassword"]>>;
  /** What the database answers to the audit row. */
  record?: Awaited<ReturnType<Deps["recordReset"]>>;
}): { deps: Deps; log: Log } {
  const log: Log = { calls: [] };
  const deps: Deps = {
    caller: () => {
      log.calls.push("caller");
      return Promise.resolve(options.caller === undefined ? ADMIN : options.caller);
    },
    isAdmin: (_jwt, uid) => {
      log.calls.push(`isAdmin:${uid}`);
      return Promise.resolve(options.adminError ? "error" : (options.admin ?? true));
    },
    ownerOf: (vendorId) => {
      log.calls.push(`ownerOf:${vendorId}`);
      return Promise.resolve(
        options.owner ?? { state: "owner", userId: OWNER, email: EMAIL },
      );
    },
    setPassword: (userId, _password) => {
      log.calls.push(`set:${userId}`);
      return Promise.resolve(options.set ?? { ok: true });
    },
    recordReset: (jwt, vendorId, userId) => {
      log.calls.push(`record:${jwt}:${vendorId}:${userId}`);
      return Promise.resolve(options.record ?? { ok: true });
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
  return new Request("https://example.test/functions/v1/reset-vendor-password", {
    method,
    headers,
    body: method === "GET" || method === "OPTIONS"
      ? undefined
      : JSON.stringify(init.body ?? { vendor_id: VENDOR, password: PASSWORD }),
  });
}
