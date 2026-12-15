import { assertEquals } from "@std/assert";
import { bearerToken, type Deps, inviteAdmin, looksLikeEmail } from "./invite.ts";

const ADMIN = "a1d00000-0000-4000-8000-000000000001";
const OTHER = "a1d00000-0000-4000-8000-000000000002";

interface Log {
  calls: string[];
  grants: { email: string; by: string }[];
}

function fakeDeps(options: {
  caller?: string | null;
  admin?: boolean;
  invite?: "invited" | "exists" | "failed";
  grant?: Awaited<ReturnType<Deps["grant"]>>;
}): { deps: Deps; log: Log } {
  const log: Log = { calls: [], grants: [] };
  const deps: Deps = {
    caller: () => {
      log.calls.push("caller");
      return Promise.resolve(options.caller === undefined ? ADMIN : options.caller);
    },
    isAdmin: (_jwt, uid) => {
      log.calls.push(`isAdmin:${uid}`);
      return Promise.resolve(options.admin ?? true);
    },
    invite: (email) => {
      log.calls.push(`invite:${email}`);
      return Promise.resolve(options.invite ?? "invited");
    },
    grant: (email, by) => {
      log.calls.push(`grant:${email}`);
      log.grants.push({ email, by });
      return Promise.resolve(options.grant ?? { ok: true, userId: OTHER, status: "approved" });
    },
  };
  return { deps, log };
}

function request(init: { method?: string; token?: string | null; body?: unknown } = {}): Request {
  const headers: Record<string, string> = { "Content-Type": "application/json" };
  const token = init.token === undefined ? "good-token" : init.token;
  if (token !== null) headers.Authorization = `Bearer ${token}`;
  const method = init.method ?? "POST";
  return new Request("https://example.test/functions/v1/invite-admin", {
    method,
    headers,
    body: method === "GET"
      ? undefined
      : JSON.stringify(init.body ?? { email: "new@marketak.test" }),
  });
}

Deno.test("anything but a POST is refused", async () => {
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
  // the admin check is the last call: nothing was created
  assertEquals(log.calls, ["caller", `isAdmin:${ADMIN}`]);
});

Deno.test("the admin check asks about the caller's own id, never one from the body", async () => {
  const { deps, log } = fakeDeps({});
  await inviteAdmin(request({ body: { email: "x@marketak.test", user_id: OTHER } }), deps);
  assertEquals(log.calls, [
    "caller",
    `isAdmin:${ADMIN}`,
    "invite:x@marketak.test",
    "grant:x@marketak.test",
  ]);
  assertEquals(log.grants, [{ email: "x@marketak.test", by: ADMIN }]);
});

Deno.test("a body that is not an address is refused and sends nothing", async () => {
  const { deps, log } = fakeDeps({});
  for (const email of ["", "no-at-sign", "two@@at.test", "spaces in@address.test"]) {
    const answer = await inviteAdmin(request({ body: { email } }), deps);
    assertEquals(answer.status, 400);
    assertEquals(answer.body.error, "bad_email");
  }
  // only the two checks ran, once per attempt: nothing was invited or granted
  assertEquals(log.calls.filter((call) => call.startsWith("invite:")), []);
  assertEquals(log.calls.filter((call) => call.startsWith("grant:")), []);
});

Deno.test("any address is fine: no domain rule", async () => {
  const { deps, log } = fakeDeps({});
  const answer = await inviteAdmin(request({ body: { email: "someone@gmail.com" } }), deps);
  assertEquals(answer.status, 200);
  assertEquals(log.calls.includes("invite:someone@gmail.com"), true);
});

Deno.test("a new address is invited and the role is granted", async () => {
  const { deps } = fakeDeps({});
  const answer = await inviteAdmin(
    request({ body: { email: " second.admin@shop.example " } }),
    deps,
  );
  assertEquals(answer.status, 200);
  assertEquals(answer.body.email, "second.admin@shop.example");
  assertEquals(answer.body.role, "admin");
  assertEquals(answer.body.status, "approved");
  assertEquals(answer.body.invited, true);
});

Deno.test("an address that already has a login is granted, and no invite is claimed", async () => {
  const { deps } = fakeDeps({ invite: "exists" });
  const answer = await inviteAdmin(request(), deps);
  assertEquals(answer.status, 200);
  assertEquals(answer.body.invited, false);
  assertEquals(answer.body.status, "approved");
});

Deno.test("a failed invite stops there: no role is granted", async () => {
  const { deps, log } = fakeDeps({ invite: "failed" });
  const answer = await inviteAdmin(request(), deps);
  assertEquals(answer.status, 502);
  assertEquals(answer.body.error, "invite_failed");
  assertEquals(log.calls.includes("grant:new@marketak.test"), false);
});

Deno.test("an invite that landed but no login row: say so, do not claim the role", async () => {
  const { deps } = fakeDeps({ grant: { ok: false, code: "no_login" } });
  const answer = await inviteAdmin(request(), deps);
  assertEquals(answer.status, 409);
  assertEquals(answer.body.error, "no_login");
  assertEquals(answer.body.invited, true);
});

Deno.test("a database failure is a server error, not a quiet success", async () => {
  const { deps } = fakeDeps({ grant: { ok: false, code: "failed" } });
  const answer = await inviteAdmin(request(), deps);
  assertEquals(answer.status, 502);
  assertEquals(answer.body.error, "grant_failed");
});

Deno.test("the token comes from the header, not from the body", () => {
  assertEquals(bearerToken(request()), "good-token");
  assertEquals(bearerToken(request({ token: null })), null);
  const header = new Request("https://example.test", { headers: { Authorization: "bearer abc" } });
  assertEquals(bearerToken(header), "abc");
});

Deno.test("an address needs an @ with something on both sides", () => {
  assertEquals(looksLikeEmail("a@b.co"), true);
  assertEquals(looksLikeEmail("  a@b.co  "), true);
  assertEquals(looksLikeEmail("a@b"), false);
  assertEquals(looksLikeEmail("@b.co"), false);
  assertEquals(looksLikeEmail("a b@c.co"), false);
});
