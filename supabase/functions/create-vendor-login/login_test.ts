import { assertEquals } from "@std/assert";
import { createVendorLogin } from "./login.ts";
import { ADMIN, fakeDeps, PASSWORD, request, VENDOR } from "./test_deps.ts";

Deno.test("the browser's preflight is answered, and every reply can be read cross-origin", async () => {
  const { deps, log } = fakeDeps({});
  const answer = await createVendorLogin(request({ method: "OPTIONS" }), deps);
  assertEquals(answer.status, 204);
  assertEquals(log.calls, []);
});

Deno.test("a method that is not POST is refused, and no token is refused before anything is read", async () => {
  const { deps, log } = fakeDeps({});
  assertEquals((await createVendorLogin(request({ method: "GET" }), deps)).status, 405);
  assertEquals(log.calls, []);
  const refused = await createVendorLogin(request({ token: null }), deps);
  assertEquals(refused.status, 401);
  assertEquals(refused.body.error, "missing_session");
  assertEquals(log.calls, []);
});

Deno.test("a call that cannot reach the auth server is not reported as a bad session", async () => {
  const { deps } = fakeDeps({});
  deps.caller = () => Promise.reject(new Error("dns error"));
  const lines: string[] = [];
  const answer = await createVendorLogin(request(), deps, (line) => lines.push(line));
  assertEquals(answer.status, 502);
  assertEquals(answer.body.error, "auth_unreachable");
  assertEquals(lines[0].includes("dns error"), true);
});

Deno.test("a token the auth server will not confirm is refused", async () => {
  const { deps, log } = fakeDeps({ caller: null });
  const answer = await createVendorLogin(request(), deps);
  assertEquals(answer.status, 401);
  assertEquals(answer.body.error, "bad_session");
  assertEquals(log.calls, ["caller"]);
});

Deno.test("someone who is not an approved admin creates nothing and links nothing", async () => {
  const { deps, log } = fakeDeps({ admin: false });
  const answer = await createVendorLogin(request(), deps);
  assertEquals(answer.status, 403);
  assertEquals(answer.body.error, "not_admin");
  // the check is about the caller's own id, and it is the last thing that happened
  assertEquals(log.calls, ["caller", `isAdmin:${ADMIN}`]);
});

Deno.test("a role check that could not be read is not a refusal", async () => {
  const { deps, log } = fakeDeps({ adminError: true });
  const answer = await createVendorLogin(request(), deps);
  assertEquals(answer.status, 502);
  assertEquals(answer.body.error, "role_check_failed");
  // nothing was created, and the admin was not told he is not one
  assertEquals(log.calls.filter((call) => call.startsWith("create:")), []);
});

Deno.test("a body with no shop, or a password too short to read out, is refused", async () => {
  const { deps, log } = fakeDeps({});
  const noShop = await createVendorLogin(request({ body: { password: PASSWORD } }), deps);
  assertEquals(noShop.status, 400);
  assertEquals(noShop.body.error, "bad_vendor");
  const noPassword = await createVendorLogin(request({ body: { vendor_id: VENDOR } }), deps);
  assertEquals(noPassword.status, 400);
  assertEquals(noPassword.body.error, "bad_password");
  const short = await createVendorLogin(
    request({ body: { vendor_id: VENDOR, password: "short" } }),
    deps,
  );
  assertEquals(short.status, 400);
  assertEquals(short.body.error, "bad_password");
  assertEquals(log.calls.filter((call) => call.startsWith("create:")), []);
});

Deno.test("a shop that is not there is refused before any login is made", async () => {
  const { deps, log } = fakeDeps({ vendor: null });
  const answer = await createVendorLogin(request(), deps);
  assertEquals(answer.status, 404);
  assertEquals(answer.body.error, "vendor_not_found");
  assertEquals(log.calls.filter((call) => call.startsWith("create:")), []);
});

Deno.test("an owner check that cannot be read creates nothing: the check fails closed", async () => {
  const { deps, log } = fakeDeps({ owner: { state: "error" } });
  const answer = await createVendorLogin(request(), deps);
  assertEquals(answer.status, 502);
  assertEquals(answer.body.error, "owner_check_failed");
  assertEquals(log.calls.filter((call) => call.startsWith("create:")), []);
});

Deno.test("a shop that already has an owner login is not given a second one", async () => {
  const { deps, log } = fakeDeps({ owner: { state: "owner", email: "owner@shop.eg" } });
  const answer = await createVendorLogin(request(), deps);
  assertEquals(answer.status, 409);
  assertEquals(answer.body.error, "owner_exists");
  assertEquals(answer.body.email, "owner@shop.eg");
  assertEquals(log.calls.filter((call) => call.startsWith("create:")), []);
});

Deno.test("the shop's own English name makes the address, and the login is linked as owner", async () => {
  const { deps, log } = fakeDeps({});
  const answer = await createVendorLogin(request(), deps);
  assertEquals(answer.status, 200);
  assertEquals(answer.body.status, "created");
  assertEquals(answer.body.email, "pizza_corner@marketak.internal");
  assertEquals(log.calls.includes("create:pizza_corner@marketak.internal"), true);
  assertEquals(
    log.calls.includes(`link:good-token:${VENDOR}:pizza_corner@marketak.internal`),
    true,
  );
  // the password is not in a log line, and neither is the body it came in
  assertEquals(log.calls.some((call) => call.includes(PASSWORD)), false);
});

Deno.test("an address that is taken gets the same name with a number", async () => {
  const { deps, log } = fakeDeps({ taken: ["pizza_corner@marketak.internal"] });
  const answer = await createVendorLogin(request(), deps);
  assertEquals(answer.status, 200);
  assertEquals(answer.body.email, "pizza_corner_2@marketak.internal");
  assertEquals(log.calls.filter((call) => call.startsWith("create:")).length, 2);
});

Deno.test("every number taken is an answer, not a login with a random name", async () => {
  const taken = Array.from(
    { length: 10 },
    (_, attempt) =>
      attempt === 0
        ? "pizza_corner@marketak.internal"
        : `pizza_corner_${attempt + 1}@marketak.internal`,
  );
  const { deps, log } = fakeDeps({ taken });
  const answer = await createVendorLogin(request(), deps);
  assertEquals(answer.status, 409);
  assertEquals(answer.body.error, "no_address");
  assertEquals(log.calls.filter((call) => call.startsWith("link:")), []);
});

Deno.test("a login that cannot be linked is taken back out again", async () => {
  const { deps, log } = fakeDeps({ link: { ok: false, code: "failed", cause: "boom" } });
  const lines: string[] = [];
  const answer = await createVendorLogin(request(), deps, (line) => lines.push(line));
  assertEquals(answer.status, 502);
  assertEquals(answer.body.error, "link_failed");
  // the login was made, then removed: no account is left with nothing to run
  assertEquals(log.calls.filter((call) => call.startsWith("delete:")).length, 1);
  assertEquals(lines.some((line) => line.includes("removed again")), true);
});

Deno.test("a link refused for the caller's role answers 403, and the login is still taken back out", async () => {
  const { deps, log } = fakeDeps({ link: { ok: false, code: "not_admin" } });
  const answer = await createVendorLogin(request(), deps);
  assertEquals(answer.status, 403);
  assertEquals(answer.body.error, "not_admin");
  assertEquals(log.calls.filter((call) => call.startsWith("delete:")).length, 1);
});

Deno.test("a link refused because the shop went away answers 409, not a broken link", async () => {
  const { deps, log } = fakeDeps({ link: { ok: false, code: "no_vendor" } });
  const answer = await createVendorLogin(request(), deps);
  assertEquals(answer.status, 409);
  assertEquals(answer.body.error, "no_vendor");
  assertEquals(log.calls.filter((call) => call.startsWith("delete:")).length, 1);
});

Deno.test("a login that cannot be taken back is named, so it can be cleaned up", async () => {
  const { deps } = fakeDeps({ link: { ok: false, code: "no_login" }, deletes: false });
  const answer = await createVendorLogin(request(), deps);
  assertEquals(answer.status, 502);
  assertEquals(answer.body.error, "link_failed_login_kept");
  assertEquals(answer.body.email, "pizza_corner@marketak.internal");
});

Deno.test("a login the auth server would not make is a failure, and nothing is linked", async () => {
  const { deps, log } = fakeDeps({
    create: { state: "failed", cause: "the admin create answered 500" },
  });
  const answer = await createVendorLogin(request(), deps);
  assertEquals(answer.status, 502);
  assertEquals(answer.body.error, "create_failed");
  assertEquals(log.calls.filter((call) => call.startsWith("link:")), []);
});

Deno.test("a shop with an owner is refused the same way whether an address was named or not", async () => {
  const { deps, log } = fakeDeps({ owner: { state: "owner", email: "owner@shop.eg" } });
  const answer = await createVendorLogin(
    request({ body: { vendor_id: VENDOR, existing_email: "other@shop.eg" } }),
    deps,
  );
  assertEquals(answer.status, 409);
  assertEquals(answer.body.error, "owner_exists");
  assertEquals(answer.body.email, "owner@shop.eg");
  // the named address was not linked on top of the owner the shop already has
  assertEquals(log.calls.filter((call) => call.startsWith("link:")), []);
});

Deno.test("an address the admin names is linked as it is: no second login, no password", async () => {
  const { deps, log } = fakeDeps({});
  const answer = await createVendorLogin(
    request({ body: { vendor_id: VENDOR, existing_email: " Owner@Shop.EG " } }),
    deps,
  );
  assertEquals(answer.status, 200);
  assertEquals(answer.body.status, "linked");
  // lowercased once, and linked without creating anything
  assertEquals(answer.body.email, "owner@shop.eg");
  assertEquals(log.calls.includes(`link:good-token:${VENDOR}:owner@shop.eg`), true);
  assertEquals(log.calls.filter((call) => call.startsWith("create:")), []);
});

Deno.test("an address nobody holds is not linked: the screen is told which address is missing", async () => {
  const { deps } = fakeDeps({ link: { ok: false, code: "no_login" } });
  const answer = await createVendorLogin(
    request({ body: { vendor_id: VENDOR, existing_email: "nobody@shop.eg" } }),
    deps,
  );
  assertEquals(answer.status, 409);
  assertEquals(answer.body.error, "no_login");
});

Deno.test("an address the admin names that is not an address is refused", async () => {
  const { deps, log } = fakeDeps({});
  const answer = await createVendorLogin(
    request({ body: { vendor_id: VENDOR, existing_email: "not-an-address" } }),
    deps,
  );
  assertEquals(answer.status, 400);
  assertEquals(answer.body.error, "bad_email");
  assertEquals(log.calls.filter((call) => call.startsWith("link:")), []);
});
