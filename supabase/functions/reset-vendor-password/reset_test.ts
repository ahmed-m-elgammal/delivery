import { assertEquals } from "@std/assert";
import { resetVendorPassword } from "./reset.ts";
import { ADMIN, EMAIL, fakeDeps, PASSWORD, request, VENDOR } from "./test_deps.ts";

Deno.test("the browser's preflight is answered, and a method that is not POST is refused", async () => {
  const { deps, log } = fakeDeps({});
  assertEquals((await resetVendorPassword(request({ method: "OPTIONS" }), deps)).status, 204);
  assertEquals((await resetVendorPassword(request({ method: "GET" }), deps)).status, 405);
  assertEquals(log.calls, []);
});

Deno.test("no token is refused before anything is read, and a bad one after the auth server says so", async () => {
  const { deps, log } = fakeDeps({});
  const missing = await resetVendorPassword(request({ token: null }), deps);
  assertEquals(missing.status, 401);
  assertEquals(missing.body.error, "missing_session");
  assertEquals(log.calls, []);

  const { deps: badDeps, log: badLog } = fakeDeps({ caller: null });
  const bad = await resetVendorPassword(request(), badDeps);
  assertEquals(bad.status, 401);
  assertEquals(bad.body.error, "bad_session");
  assertEquals(badLog.calls, ["caller"]);
});

Deno.test("a call that cannot reach the auth server is not reported as a bad session", async () => {
  const { deps } = fakeDeps({});
  deps.caller = () => Promise.reject(new Error("dns error"));
  const lines: string[] = [];
  const answer = await resetVendorPassword(request(), deps, (line) => lines.push(line));
  assertEquals(answer.status, 502);
  assertEquals(answer.body.error, "auth_unreachable");
  assertEquals(lines[0].includes("dns error"), true);
});

Deno.test("someone who is not an approved admin changes no password and writes no row", async () => {
  const { deps, log } = fakeDeps({ admin: false });
  const answer = await resetVendorPassword(request(), deps);
  assertEquals(answer.status, 403);
  assertEquals(answer.body.error, "not_admin");
  // the check is about the caller's own id, and it is the last thing that happened
  assertEquals(log.calls, ["caller", `isAdmin:${ADMIN}`]);
});

Deno.test("a role check that could not be read is not a refusal", async () => {
  const { deps, log } = fakeDeps({ adminError: true });
  const answer = await resetVendorPassword(request(), deps);
  assertEquals(answer.status, 502);
  assertEquals(answer.body.error, "role_check_failed");
  assertEquals(log.calls.filter((call) => call.startsWith("set:")), []);
});

Deno.test("a body with no shop, or a password nobody could read out, is refused", async () => {
  const { deps, log } = fakeDeps({});
  const noShop = await resetVendorPassword(request({ body: { password: PASSWORD } }), deps);
  assertEquals(noShop.status, 400);
  assertEquals(noShop.body.error, "bad_vendor");

  for (const password of ["short", "onlylettersandnospaces", "1234567890123", "Kx7m Qp2rTv9w"]) {
    const answer = await resetVendorPassword(
      request({ body: { vendor_id: VENDOR, password } }),
      deps,
    );
    assertEquals(answer.status, 400, `${password} must be refused`);
    assertEquals(answer.body.error, "bad_password");
  }
  assertEquals(log.calls.filter((call) => call.startsWith("set:")), []);
});

Deno.test("a shop with no owner login is answered plainly, and nothing is changed", async () => {
  const { deps, log } = fakeDeps({ owner: { state: "none" } });
  const answer = await resetVendorPassword(request(), deps);
  assertEquals(answer.status, 409);
  assertEquals(answer.body.error, "no_owner_login");
  assertEquals(log.calls.filter((call) => call.startsWith("set:")), []);
  assertEquals(log.calls.filter((call) => call.startsWith("record:")), []);
});

Deno.test("a shop that is gone is its own answer, not a shop with no login", async () => {
  const { deps } = fakeDeps({ owner: { state: "no_vendor" } });
  const answer = await resetVendorPassword(request(), deps);
  assertEquals(answer.status, 404);
  assertEquals(answer.body.error, "vendor_not_found");
});

Deno.test("an owner read that failed changes nothing: the check fails closed", async () => {
  const { deps, log } = fakeDeps({ owner: { state: "error" } });
  const answer = await resetVendorPassword(request(), deps);
  assertEquals(answer.status, 502);
  assertEquals(answer.body.error, "owner_check_failed");
  assertEquals(log.calls.filter((call) => call.startsWith("set:")), []);
});

Deno.test("a login the auth server no longer has is said so, not reported as a failure", async () => {
  const { deps, log } = fakeDeps({ set: { ok: false, code: "gone" } });
  const answer = await resetVendorPassword(request(), deps);
  assertEquals(answer.status, 409);
  assertEquals(answer.body.error, "login_gone");
  assertEquals(log.calls.filter((call) => call.startsWith("record:")), []);
});

Deno.test("a password the auth server refused is a failure, and no row is written for it", async () => {
  const { deps, log } = fakeDeps({
    set: { ok: false, code: "failed", cause: "422 weak_password" },
  });
  const answer = await resetVendorPassword(request(), deps);
  assertEquals(answer.status, 502);
  assertEquals(answer.body.error, "reset_failed");
  assertEquals(log.calls.filter((call) => call.startsWith("record:")), []);
});

Deno.test("the password is set first and the row is written second, for the same login", async () => {
  const { deps, log } = fakeDeps({});
  const lines: string[] = [];
  const answer = await resetVendorPassword(request(), deps, (line) => lines.push(line));
  assertEquals(answer.status, 200);
  assertEquals(answer.body.status, "reset");
  assertEquals(answer.body.email, EMAIL);
  assertEquals(log.calls, [
    "caller",
    `isAdmin:${ADMIN}`,
    `ownerOf:${VENDOR}`,
    `set:a1d00000-0000-4000-8000-000000000002`,
    `record:good-token:${VENDOR}:a1d00000-0000-4000-8000-000000000002`,
  ]);
  // the log names the caller and the shop, and never the password
  assertEquals(lines.some((line) => line.includes(PASSWORD)), false);
  assertEquals(lines[0].includes(VENDOR) && lines[0].includes(ADMIN), true);
});

Deno.test("a row that could not be written says the password changed, not that the reset failed", async () => {
  const { deps } = fakeDeps({
    record: { ok: false, code: "failed", cause: "the rpc answered 500" },
  });
  const answer = await resetVendorPassword(request(), deps);
  assertEquals(answer.status, 502);
  assertEquals(answer.body.error, "audit_failed");
});

Deno.test("any row failure after the password changed reads as the trail not taking it", async () => {
  // the password is already the new one, so "you are not an admin" would be read
  // as "nothing happened". Every reason becomes the same true sentence, and the
  // reason goes to the log.
  for (const code of ["not_admin", "no_owner", "no_vendor", "failed"] as const) {
    const lines: string[] = [];
    const answer = await resetVendorPassword(
      request(),
      fakeDeps({ record: { ok: false, code } }).deps,
      (line) => lines.push(line),
    );
    assertEquals(answer.status, 502, code);
    assertEquals(answer.body.error, "audit_failed", code);
    assertEquals(
      lines.some((line) => line.includes("the password was set and the row was not")),
      true,
      `${code} must leave the reason in the log`,
    );
  }
});

Deno.test("asking without a password reads the login and changes nothing", async () => {
  const { deps, log } = fakeDeps({});
  const answer = await resetVendorPassword(request({ body: { vendor_id: VENDOR } }), deps);
  assertEquals(answer.status, 200);
  assertEquals(answer.body.status, "owner");
  assertEquals(answer.body.email, EMAIL);
  // the read is the sheet naming the login: no password call, no row
  assertEquals(log.calls.filter((call) => call.startsWith("set:")), []);
  assertEquals(log.calls.filter((call) => call.startsWith("record:")), []);
});

Deno.test("a read of a shop with no owner login is the same plain answer", async () => {
  const { deps } = fakeDeps({ owner: { state: "none" } });
  const answer = await resetVendorPassword(request({ body: { vendor_id: VENDOR } }), deps);
  assertEquals(answer.status, 409);
  assertEquals(answer.body.error, "no_owner_login");
});

Deno.test("a body that is not JSON is refused before the shop is read", async () => {
  const { deps, log } = fakeDeps({});
  const req = new Request("https://example.test/functions/v1/reset-vendor-password", {
    method: "POST",
    headers: { Authorization: "Bearer good-token", "Content-Type": "application/json" },
    body: "{not json",
  });
  const answer = await resetVendorPassword(req, deps);
  assertEquals(answer.status, 400);
  assertEquals(answer.body.error, "bad_body");
  assertEquals(log.calls.filter((call) => call.startsWith("ownerOf:")), []);
});
