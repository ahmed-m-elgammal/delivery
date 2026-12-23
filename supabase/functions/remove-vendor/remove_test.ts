// The order the removal runs in, and every answer the screen can receive.
//
// The calls are injected, so the whole flow is tested with no network: the
// shop is removed on the caller's token, and a login is deleted only after its
// own facts have been read and it turns out to be nothing but this shop's.

import { assert, assertEquals } from "@std/assert";
import { type Deps, type LoginFacts, mayBeRemoved, removeVendor } from "./remove.ts";

const ADMIN = "a1d00000-0000-4000-8000-000000000001";
const VENDOR = "b2e00000-0000-4000-8000-000000000001";
const LOGIN = "c3f00000-0000-4000-8000-000000000001";

const SHOP_LOGIN: LoginFacts = {
  email: "pizza_corner@marketak.internal",
  ownsShop: false,
  isAdmin: false,
  isRider: false,
  hasOrders: false,
};

function fakeDeps(options: {
  caller?: string | null;
  admin?: boolean;
  adminError?: boolean;
  shop?: Awaited<ReturnType<Deps["removeShop"]>>;
  facts?: LoginFacts | null;
  deletes?: boolean;
} = {}): { deps: Deps; calls: string[] } {
  const calls: string[] = [];
  const deps: Deps = {
    caller: () => {
      calls.push("caller");
      return Promise.resolve(options.caller === undefined ? ADMIN : options.caller);
    },
    isAdmin: () => {
      calls.push("isAdmin");
      return Promise.resolve(options.adminError ? "error" : (options.admin ?? true));
    },
    removeShop: (_jwt, vendorId) => {
      calls.push(`removeShop:${vendorId}`);
      return Promise.resolve(options.shop ?? { ok: true, logins: [LOGIN] });
    },
    loginFacts: (userId) => {
      calls.push(`loginFacts:${userId}`);
      return Promise.resolve(options.facts === undefined ? SHOP_LOGIN : options.facts);
    },
    deleteLogin: (userId) => {
      calls.push(`deleteLogin:${userId}`);
      return Promise.resolve(options.deletes ?? true);
    },
  };
  return { deps, calls };
}

function request(body: unknown = { vendor_id: VENDOR }, token: string | null = "jwt"): Request {
  const headers: Record<string, string> = { "Content-Type": "application/json" };
  if (token) headers.Authorization = `Bearer ${token}`;
  return new Request("https://example.test/remove-vendor", {
    method: "POST",
    headers,
    body: JSON.stringify(body),
  });
}

Deno.test("no session is refused before anything is read", async () => {
  const { deps, calls } = fakeDeps();
  const answer = await removeVendor(request({}, null), deps);
  assertEquals(answer.status, 401);
  assertEquals(answer.body.error, "missing_session");
  assertEquals(calls, []);
});

Deno.test("a token the auth server will not confirm is not an admin", async () => {
  const { deps, calls } = fakeDeps({ caller: null });
  const answer = await removeVendor(request(), deps);
  assertEquals(answer.status, 401);
  assertEquals(answer.body.error, "bad_session");
  assertEquals(calls.includes("removeShop:" + VENDOR), false);
});

Deno.test("a caller who is not an admin removes nothing", async () => {
  const { deps, calls } = fakeDeps({ admin: false });
  const answer = await removeVendor(request(), deps);
  assertEquals(answer.status, 403);
  assertEquals(answer.body.error, "not_admin");
  assertEquals(calls.includes("removeShop:" + VENDOR), false);
});

Deno.test("a role check that could not be read is not a refusal", async () => {
  const { deps } = fakeDeps({ adminError: true });
  const answer = await removeVendor(request(), deps);
  assertEquals(answer.status, 502);
  assertEquals(answer.body.error, "role_check_failed");
});

Deno.test("a shop with an order is refused, and no login is touched", async () => {
  const { deps, calls } = fakeDeps({ shop: { ok: false, code: "has_orders" } });
  const answer = await removeVendor(request(), deps);
  assertEquals(answer.status, 409);
  assertEquals(answer.body.error, "has_orders");
  assertEquals(calls.some((call) => call.startsWith("deleteLogin")), false);
});

Deno.test("a shop with a promo code, and one with a rider, say so apart", async () => {
  const promo = await removeVendor(
    request(),
    fakeDeps({ shop: { ok: false, code: "has_promos" } }).deps,
  );
  assertEquals(promo.status, 409);
  assertEquals(promo.body.error, "has_promos");
  const rider = await removeVendor(
    request(),
    fakeDeps({ shop: { ok: false, code: "has_riders" } }).deps,
  );
  assertEquals(rider.status, 409);
  assertEquals(rider.body.error, "has_riders");
});

Deno.test("the removal answers a shop that is not there as not found", async () => {
  const answer = await removeVendor(
    request(),
    fakeDeps({ shop: { ok: false, code: "no_vendor" } }).deps,
  );
  assertEquals(answer.status, 404);
  assertEquals(answer.body.error, "vendor_not_found");
});

Deno.test("the shop is removed first, then the login that runs nothing else", async () => {
  const { deps, calls } = fakeDeps();
  const answer = await removeVendor(request(), deps);
  assertEquals(answer.status, 200);
  assertEquals(answer.body, {
    removed: true,
    logins_removed: [SHOP_LOGIN.email],
    logins_kept: [],
  });
  assertEquals(calls, [
    "caller",
    "isAdmin",
    `removeShop:${VENDOR}`,
    `loginFacts:${LOGIN}`,
    `deleteLogin:${LOGIN}`,
  ]);
});

Deno.test("a login that still runs another shop is left alone", async () => {
  const { deps, calls } = fakeDeps({ facts: { ...SHOP_LOGIN, ownsShop: true } });
  const answer = await removeVendor(request(), deps);
  assertEquals(answer.status, 200);
  assertEquals(answer.body.logins_removed, []);
  assertEquals(answer.body.logins_kept, [SHOP_LOGIN.email]);
  assertEquals(calls.includes(`deleteLogin:${LOGIN}`), false);
});

Deno.test("a login that is not a shop login is never deleted", async () => {
  for (
    const facts of [
      { ...SHOP_LOGIN, email: "ali@example.com" },
      { ...SHOP_LOGIN, isAdmin: true },
      { ...SHOP_LOGIN, isRider: true },
      { ...SHOP_LOGIN, hasOrders: true },
    ]
  ) {
    const { deps, calls } = fakeDeps({ facts });
    const answer = await removeVendor(request(), deps);
    assertEquals(answer.body.logins_removed, []);
    assertEquals(calls.includes(`deleteLogin:${LOGIN}`), false);
  }
  const { deps, calls } = fakeDeps({ facts: null });
  const answer = await removeVendor(request(), deps);
  assertEquals(answer.body.logins_removed, []);
  assertEquals(calls.includes(`deleteLogin:${LOGIN}`), false);
});

Deno.test("the shop stays removed when the login delete fails, and says which login stayed", async () => {
  const { deps } = fakeDeps({ deletes: false });
  const answer = await removeVendor(request(), deps);
  assertEquals(answer.status, 200);
  assertEquals(answer.body.removed, true);
  assertEquals(answer.body.logins_kept, [SHOP_LOGIN.email]);
});

Deno.test("mayBeRemoved reads the address on the internal domain, in any case", () => {
  assert(mayBeRemoved(SHOP_LOGIN));
  assert(mayBeRemoved({ ...SHOP_LOGIN, email: "Pizza_Corner@Marketak.Internal" }));
  assert(!mayBeRemoved({ ...SHOP_LOGIN, email: null }));
  assert(!mayBeRemoved(null));
});

Deno.test("a body without a shop is refused before the removal", async () => {
  const { deps, calls } = fakeDeps();
  const answer = await removeVendor(request({ vendor_id: "  " }), deps);
  assertEquals(answer.status, 400);
  assertEquals(answer.body.error, "bad_vendor");
  assertEquals(calls.includes(`removeShop:${VENDOR}`), false);
});
