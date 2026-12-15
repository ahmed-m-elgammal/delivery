import { assertEquals } from "@std/assert";
import { bearerToken, CORS_HEADERS, inviteAdmin, looksLikeEmail } from "./invite.ts";
import { ADMIN, EXISTING, fakeDeps, NEW_LOGIN, request } from "./test_deps.ts";

Deno.test("the browser's preflight is answered, and every reply can be read cross-origin", async () => {
  const { deps, log } = fakeDeps({});
  const answer = await inviteAdmin(request({ method: "OPTIONS" }), deps);
  assertEquals(answer.status, 204);
  // nothing was asked of the database for a preflight
  assertEquals(log.calls, []);
  assertEquals(CORS_HEADERS["Access-Control-Allow-Origin"], "*");
  assertEquals(
    CORS_HEADERS["Access-Control-Allow-Headers"].includes("authorization"),
    true,
  );
  assertEquals(CORS_HEADERS["Access-Control-Allow-Methods"].includes("POST"), true);
});

Deno.test("a method that is not POST is still refused after the preflight branch", async () => {
  const { deps, log } = fakeDeps({});
  const answer = await inviteAdmin(request({ method: "GET" }), deps);
  assertEquals(answer.status, 405);
  assertEquals(log.calls, []);
});

Deno.test("no token is refused before anything is read", async () => {
  const { deps, log } = fakeDeps({});
  const answer = await inviteAdmin(request({ token: null }), deps);
  assertEquals(answer.status, 401);
  assertEquals(answer.body.error, "missing_session");
  assertEquals(log.calls, []);
});

Deno.test("a call that cannot reach the auth server is not reported as a bad session", async () => {
  const { deps } = fakeDeps({});
  deps.caller = () => Promise.reject(new Error("dns error"));
  const lines: string[] = [];
  const answer = await inviteAdmin(request(), deps, (line) => lines.push(line));
  assertEquals(answer.status, 502);
  assertEquals(answer.body.error, "auth_unreachable");
  // and the reason is in the log, where the next run can read it
  assertEquals(lines.length, 1);
  assertEquals(lines[0].includes("dns error"), true);
});

Deno.test("a token the auth server will not confirm is refused", async () => {
  const { deps, log } = fakeDeps({ caller: null });
  const answer = await inviteAdmin(request(), deps);
  assertEquals(answer.status, 401);
  assertEquals(answer.body.error, "bad_session");
  assertEquals(log.calls, ["caller"]);
});

Deno.test("someone who is not an approved admin gets nothing: no invite, no role", async () => {
  const { deps, log } = fakeDeps({ admin: false });
  const answer = await inviteAdmin(request(), deps);
  assertEquals(answer.status, 403);
  assertEquals(answer.body.error, "not_admin");
  assertEquals(log.calls, ["caller", `isAdmin:${ADMIN}`]);
});

Deno.test("the admin check asks about the caller's own id, never one from the body", async () => {
  const { deps, log } = fakeDeps({});
  await inviteAdmin(request({ body: { email: "x@marketak.test", user_id: EXISTING } }), deps);
  assertEquals(log.calls.slice(0, 2), ["caller", `isAdmin:${ADMIN}`]);
});

Deno.test("a body that is not an address is refused and sends nothing", async () => {
  const { deps, log } = fakeDeps({});
  for (const email of ["", "no-at-sign", "two@@at.test", "spaces in@address.test"]) {
    const answer = await inviteAdmin(request({ body: { email } }), deps);
    assertEquals(answer.status, 400);
    assertEquals(answer.body.error, "bad_email");
  }
  assertEquals(log.calls.filter((call) => call.startsWith("invite:")), []);
  assertEquals(log.calls.filter((call) => call.startsWith("grant:")), []);
});

Deno.test("any address is fine: no domain rule", async () => {
  const { deps, log } = fakeDeps({});
  const answer = await inviteAdmin(request({ body: { email: "someone@gmail.com" } }), deps);
  assertEquals(answer.status, 200);
  assertEquals(log.calls.includes("invite:someone@gmail.com"), true);
});

Deno.test("a new address is invited, and the grant is keyed by the login GoTrue made", async () => {
  const { deps, log } = fakeDeps({});
  const answer = await inviteAdmin(
    request({ body: { email: " second.admin@shop.example " } }),
    deps,
  );
  assertEquals(answer.status, 200);
  assertEquals(answer.body.email, "second.admin@shop.example");
  assertEquals(answer.body.status, "approved");
  assertEquals(answer.body.invited, true);
  // the id, never the address
  assertEquals(log.calls.includes(`grant:${NEW_LOGIN}:${ADMIN}`), true);
});

Deno.test("a mixed-case address is lowercased before anything looks it up", async () => {
  const { deps, log } = fakeDeps({});
  const answer = await inviteAdmin(request({ body: { email: " New.Admin@Marketak.Test " } }), deps);
  assertEquals(answer.status, 200);
  assertEquals(answer.body.email, "new.admin@marketak.test");
  // the lookup, the invite and the grant all see one spelling of it
  assertEquals(log.calls.includes("findLogin:new.admin@marketak.test"), true);
  assertEquals(log.calls.includes("invite:new.admin@marketak.test"), true);
});
