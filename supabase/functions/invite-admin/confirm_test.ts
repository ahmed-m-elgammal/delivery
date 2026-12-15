import { assertEquals } from "@std/assert";
import { bearerToken, inviteAdmin, looksLikeEmail } from "./invite.ts";
import { ADMIN, EXISTING, fakeDeps, NEW_LOGIN, request } from "./test_deps.ts";

// The second step: what happens when the address already belongs to a login.
Deno.test("an address that already has a login is not promoted from one click", async () => {
  const { deps, log } = fakeDeps({
    existing: { userId: EXISTING, name: "A Customer" },
  });
  const answer = await inviteAdmin(request({ body: { email: "customer@marketak.test" } }), deps);
  assertEquals(answer.status, 409);
  assertEquals(answer.body.error, "exists");
  assertEquals(answer.body.user_id, EXISTING);
  assertEquals(answer.body.name, "A Customer");
  assertEquals(answer.body.already_admin, false);
  // nothing was created and nothing was written
  assertEquals(log.calls.filter((call) => call.startsWith("invite:")), []);
  assertEquals(log.calls.filter((call) => call.startsWith("grant:")), []);
});

Deno.test("the second step grants the account the admin was shown", async () => {
  const { deps, log } = fakeDeps({
    existing: { userId: EXISTING, name: "A Customer" },
  });
  const answer = await inviteAdmin(
    request({ body: { email: "customer@marketak.test", confirm_user_id: EXISTING } }),
    deps,
  );
  assertEquals(answer.status, 200);
  assertEquals(answer.body.invited, false);
  assertEquals(answer.body.status, "approved");
  assertEquals(log.calls.includes(`grant:${EXISTING}:${ADMIN}`), true);
  // no invite is sent to an address that already has a login
  assertEquals(log.calls.filter((call) => call.startsWith("invite:")), []);
});

Deno.test("a login nobody has ever used is not promoted, even when the admin confirms it", async () => {
  const { deps, log } = fakeDeps({
    existing: { userId: EXISTING, name: "Somebody Who Registered First" },
    neverSignedIn: true,
  });
  const answer = await inviteAdmin(
    request({ body: { email: "new.hire@marketak.test", confirm_user_id: EXISTING } }),
    deps,
  );
  assertEquals(answer.status, 409);
  assertEquals(answer.body.error, "never_signed_in");
  assertEquals(log.calls.filter((call) => call.startsWith("grant:")), []);
});

Deno.test("the question about an existing login says when it was made and that it was never used", async () => {
  const { deps } = fakeDeps({
    existing: { userId: EXISTING, name: "Somebody" },
    neverSignedIn: true,
  });
  const answer = await inviteAdmin(request({ body: { email: "x@marketak.test" } }), deps);
  assertEquals(answer.status, 409);
  assertEquals(answer.body.never_signed_in, true);
  assertEquals(answer.body.created_at, "2026-12-01T09:00:00.000Z");
});

Deno.test("every call leaves a line naming the caller and the address", async () => {
  const { deps } = fakeDeps({});
  const lines: string[] = [];
  await inviteAdmin(
    request({ body: { email: "logged@marketak.test" } }),
    deps,
    (line) => lines.push(line),
  );
  assertEquals(lines.length, 1);
  assertEquals(lines[0].includes("logged@marketak.test"), true);
  assertEquals(lines[0].includes(ADMIN), true);
});

Deno.test("the second step refuses when the address and the account no longer agree", async () => {
  const { deps, log } = fakeDeps({ existing: { userId: NEW_LOGIN, name: "Someone else" } });
  const answer = await inviteAdmin(
    request({ body: { email: "customer@marketak.test", confirm_user_id: EXISTING } }),
    deps,
  );
  assertEquals(answer.status, 409);
  assertEquals(answer.body.error, "changed");
  assertEquals(log.calls.filter((call) => call.startsWith("grant:")), []);
});

Deno.test("the second step with no login at all grants nothing", async () => {
  const { deps, log } = fakeDeps({ existing: null });
  const answer = await inviteAdmin(
    request({ body: { email: "gone@marketak.test", confirm_user_id: EXISTING } }),
    deps,
  );
  assertEquals(answer.status, 409);
  assertEquals(answer.body.error, "no_login");
  assertEquals(log.calls.filter((call) => call.startsWith("grant:")), []);
});

Deno.test("a failed invite stops there: no role is granted", async () => {
  const { deps, log } = fakeDeps({ invite: { state: "failed", cause: "invite answered 429" } });
  const answer = await inviteAdmin(request(), deps);
  assertEquals(answer.status, 502);
  assertEquals(answer.body.error, "invite_failed");
  assertEquals(log.calls.filter((call) => call.startsWith("grant:")), []);
});

Deno.test("the invite's cause goes to the log, not to the browser", async () => {
  const { deps } = fakeDeps({ invite: { state: "failed", cause: "invite answered 429" } });
  const lines: string[] = [];
  const answer = await inviteAdmin(request(), deps, (line) => lines.push(line));
  assertEquals(answer.body.error, "invite_failed");
  assertEquals(lines.some((line) => line.includes("invite answered 429")), true);
});

Deno.test("the grant's cause goes to the log too", async () => {
  const { deps } = fakeDeps({
    grant: { ok: false, code: "failed", cause: "grant_admin answered 500: boom" },
  });
  const lines: string[] = [];
  const answer = await inviteAdmin(request(), deps, (line) => lines.push(line));
  assertEquals(answer.status, 502);
  assertEquals(answer.body.error, "grant_failed");
  assertEquals(lines.some((line) => line.includes("grant_admin answered 500")), true);
});

Deno.test("a login that appeared mid-flight is reported as the account it is", async () => {
  const { deps } = fakeDeps({
    invite: { state: "exists" },
    existing: { userId: EXISTING, name: "Raced" },
  });
  const answer = await inviteAdmin(request(), deps);
  assertEquals(answer.status, 409);
  assertEquals(answer.body.error, "exists");
  assertEquals(answer.body.user_id, EXISTING);
});

Deno.test("a grant that does not read back as approved is a failure, never a success", async () => {
  const { deps } = fakeDeps({ grant: { ok: true, status: "requested", alreadyAdmin: false } });
  const answer = await inviteAdmin(request(), deps);
  assertEquals(answer.status, 502);
  assertEquals(answer.body.error, "grant_failed");
});

Deno.test("the database's own refusals keep their meaning", async () => {
  const notAdmin = await inviteAdmin(
    request(),
    fakeDeps({ grant: { ok: false, code: "not_admin" } }).deps,
  );
  assertEquals(notAdmin.status, 403);
  assertEquals(notAdmin.body.error, "not_admin");

  const noLogin = await inviteAdmin(
    request(),
    fakeDeps({ grant: { ok: false, code: "no_login" } }).deps,
  );
  assertEquals(noLogin.status, 409);
  assertEquals(noLogin.body.error, "no_login");
  assertEquals(noLogin.body.invited, true);
});

Deno.test("an admin who already held the role is reported as such", async () => {
  const { deps } = fakeDeps({
    existing: { userId: EXISTING, name: "Ops" },
    existingIsAdmin: true,
  });
  const answer = await inviteAdmin(request({ body: { email: "ops@marketak.test" } }), deps);
  assertEquals(answer.status, 409);
  assertEquals(answer.body.already_admin, true);
});

Deno.test("the token comes from the header, not from the body", () => {
  assertEquals(bearerToken(request()), "good-token");
  assertEquals(bearerToken(request({ token: null })), null);
  const header = new Request("https://example.test", { headers: { Authorization: "bearer abc" } });
  assertEquals(bearerToken(header), "abc");
});

Deno.test("an address needs something before and after the @, and a dot in the domain", () => {
  assertEquals(looksLikeEmail("a@b.co"), true);
  assertEquals(looksLikeEmail("  a@b.co  "), true);
  assertEquals(looksLikeEmail("a@b"), false);
  assertEquals(looksLikeEmail("@b.co"), false);
  assertEquals(looksLikeEmail("a b@c.co"), false);
});
