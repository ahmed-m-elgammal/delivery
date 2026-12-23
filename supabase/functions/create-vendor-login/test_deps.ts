// Shared fakes for the create-vendor-login tests: one set of doubles, so no test
// file needs its own copy (and none of them goes over the line cap).
import type { Deps, OwnerAnswer, VendorFacts } from "./login.ts";

export const ADMIN = "a1d00000-0000-4000-8000-000000000001";
export const NEW_LOGIN = "a1d00000-0000-4000-8000-000000000002";
export const VENDOR = "b2e00000-0000-4000-8000-000000000001";
export const SHOP: VendorFacts = { nameEn: "Pizza Corner", slug: "pizza-corner" };
export const PASSWORD = "Kx7mQp2rTv9wZd4n";

export interface Log {
  calls: string[];
}

export function fakeDeps(options: {
  caller?: string | null;
  admin?: boolean;
  /** The role check itself could not be read. */
  adminError?: boolean;
  vendor?: VendorFacts | null;
  owner?: OwnerAnswer;
  /** The addresses that already have a login, in the order they are asked about. */
  taken?: string[];
  create?: Awaited<ReturnType<Deps["createLogin"]>>;
  link?: Awaited<ReturnType<Deps["linkOwner"]>>;
  /** False when the login this call made cannot be removed again. */
  deletes?: boolean;
}): { deps: Deps; log: Log } {
  const log: Log = { calls: [] };
  const taken = options.taken ?? [];
  let made = 0;
  const deps: Deps = {
    caller: () => {
      log.calls.push("caller");
      return Promise.resolve(options.caller === undefined ? ADMIN : options.caller);
    },
    isAdmin: (_jwt, uid) => {
      log.calls.push(`isAdmin:${uid}`);
      return Promise.resolve(options.adminError ? "error" : (options.admin ?? true));
    },
    vendor: (vendorId) => {
      log.calls.push(`vendor:${vendorId}`);
      return Promise.resolve(options.vendor === undefined ? SHOP : options.vendor);
    },
    ownerOf: (vendorId) => {
      log.calls.push(`ownerOf:${vendorId}`);
      return Promise.resolve(options.owner ?? { state: "none" });
    },
    createLogin: (email, _password) => {
      log.calls.push(`create:${email}`);
      if (options.create) return Promise.resolve(options.create);
      if (taken.includes(email)) return Promise.resolve({ state: "exists" });
      made += 1;
      return Promise.resolve({ state: "created", userId: `${NEW_LOGIN}-${made}` });
    },
    linkOwner: (jwt, vendorId, email) => {
      log.calls.push(`link:${jwt}:${vendorId}:${email}`);
      return Promise.resolve(options.link ?? { ok: true });
    },
    deleteLogin: (userId) => {
      log.calls.push(`delete:${userId}`);
      return Promise.resolve(options.deletes ?? true);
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
  return new Request("https://example.test/functions/v1/create-vendor-login", {
    method,
    headers,
    body: method === "GET" || method === "OPTIONS"
      ? undefined
      : JSON.stringify(init.body ?? { vendor_id: VENDOR, password: PASSWORD }),
  });
}
