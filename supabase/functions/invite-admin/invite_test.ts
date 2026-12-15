import { assertEquals } from "@std/assert";
import { bearerToken, CORS_HEADERS, type Deps, inviteAdmin, looksLikeEmail } from "./invite.ts";

const ADMIN = "a1d00000-0000-4000-8000-000000000001";
const NEW_LOGIN = "a1d00000-0000-4000-8000-000000000002";
const EXISTING = "a1d00000-0000-4000-8000-000000000003";

interface Log {
  calls: string[];
}

function fakeDeps(options: {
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

function request(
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
