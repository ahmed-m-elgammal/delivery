import { assertEquals } from "@std/assert";
import { httpDeps } from "./supabase.ts";

const project = { url: "https://project.test/", anonKey: "anon", serviceKey: "service" };

function answering(status: number, body: unknown = {}): typeof fetch {
  return () => Promise.resolve(new Response(JSON.stringify(body), { status }));
}

/** Records the calls, so a test can check the url, the key and the token used. */
function recording(status: number, body: unknown = {}) {
  const seen: { url: string; init?: RequestInit }[] = [];
  const send = ((url: string | URL | Request, init?: RequestInit) => {
    seen.push({ url: String(url), init });
    return Promise.resolve(new Response(JSON.stringify(body), { status }));
  }) as typeof fetch;
  return { send, seen };
}

const headersOf = (index: number, seen: { init?: RequestInit }[]) =>
  seen[index].init?.headers as Record<string, string>;

Deno.test("a token the auth server confirms gives its uid", async () => {
  assertEquals(await httpDeps(project, answering(200, { id: "uid-1" })).caller("jwt"), "uid-1");
  assertEquals(await httpDeps(project, answering(401)).caller("jwt"), null);
});

Deno.test("the admin check runs on the caller's token, never the service key", async () => {
  const { send, seen } = recording(200, [{ status: "approved" }]);
  assertEquals(await httpDeps(project, send).isAdmin("caller-jwt", "uid-1"), true);
  assertEquals(seen[0].url.startsWith("https://project.test/rest/v1/user_roles?"), true);
  assertEquals(headersOf(0, seen).Authorization, "Bearer caller-jwt");
  assertEquals(headersOf(0, seen).apikey, "anon");
  assertEquals(seen[0].url.includes("role=eq.admin"), true);
  assertEquals(seen[0].url.includes("status=eq.approved"), true);
});

Deno.test("no admin row, a refused read, or an unreachable database all answer no", async () => {
  assertEquals(await httpDeps(project, answering(200, [])).isAdmin("jwt", "uid"), false);
  assertEquals(
    await httpDeps(project, answering(403, { message: "denied" })).isAdmin("jwt", "uid"),
    false,
  );
  const down = (() => Promise.reject(new Error("offline"))) as typeof fetch;
  assertEquals(await httpDeps(project, down).isAdmin("jwt", "uid"), false);
});

Deno.test("the login behind an address is found on the service key, live accounts only", async () => {
  const { send, seen } = recording(200, [{ id: "uid-2", display_name: "Ops" }]);
  assertEquals(await httpDeps(project, send).findLogin("a@b.co"), {
    userId: "uid-2",
    name: "Ops",
  });
  assertEquals(seen[0].url.includes("email=eq.a%40b.co"), true);
  assertEquals(seen[0].url.includes("deleted_at=is.null"), true);
  assertEquals(headersOf(0, seen).Authorization, "Bearer service");

  // a blank name stays null so the screen can fall back to the address
  const blank = recording(200, [{ id: "uid-3", display_name: "  " }]);
  assertEquals(await httpDeps(project, blank.send).findLogin("a@b.co"), {
    userId: "uid-3",
    name: null,
  });

  assertEquals(await httpDeps(project, answering(200, [])).findLogin("a@b.co"), null);
  const down = (() => Promise.reject(new Error("offline"))) as typeof fetch;
  assertEquals(await httpDeps(project, down).findLogin("a@b.co"), null);
});

Deno.test("whether that login is already an admin is a service-key read", async () => {
  const { send, seen } = recording(200, [{ status: "approved" }]);
  assertEquals(await httpDeps(project, send).isAdminUser("uid-2"), true);
  assertEquals(headersOf(0, seen).Authorization, "Bearer service");
});

Deno.test("the invite goes to GoTrue on the service key and answers with the login it made", async () => {
  const { send, seen } = recording(200, { id: "uid-2" });
  assertEquals(await httpDeps(project, send).invite("new@marketak.test"), {
    state: "invited",
    userId: "uid-2",
  });
  assertEquals(seen[0].url, "https://project.test/auth/v1/invite");
  assertEquals(seen[0].init?.method, "POST");
  assertEquals(headersOf(0, seen).Authorization, "Bearer service");
  assertEquals(seen[0].init?.body, JSON.stringify({ email: "new@marketak.test" }));
});

Deno.test("an invite answer with no id is a failure: there would be nothing to grant", async () => {
  assertEquals(await httpDeps(project, answering(200, {})).invite("a@b.co"), {
    state: "failed",
    cause: "invite answered with no id",
  });
});

Deno.test("an address that already has a login is not a failure", async () => {
  assertEquals(await httpDeps(project, answering(422, { code: "email_exists" })).invite("a@b.co"), {
    state: "exists",
  });
  assertEquals(await httpDeps(project, answering(409)).invite("a@b.co"), { state: "exists" });
});

Deno.test("the project's own mailer has its own answers", async () => {
  // 429, or GoTrue's own code for it: the built-in mailer's hourly limit
  assertEquals(await httpDeps(project, answering(429)).invite("a@b.co"), {
    state: "rate_limited",
  });
  assertEquals(
    await httpDeps(project, answering(422, { code: "over_email_send_rate_limit" })).invite(
      "a@b.co",
    ),
    { state: "rate_limited" },
  );
  // an address the built-in mailer will not send to at all
  assertEquals(
    await httpDeps(project, answering(422, { code: "email_address_not_authorized" })).invite(
      "a@b.co",
    ),
    { state: "address_not_authorized" },
  );
});

Deno.test("anything else that goes wrong is a failure, not a sent invite", async () => {
  assertEquals(await httpDeps(project, answering(500)).invite("a@b.co"), {
    state: "failed",
    cause: "invite answered 500",
  });
  const down = (() => Promise.reject(new Error("offline"))) as typeof fetch;
  assertEquals(await httpDeps(project, down).invite("a@b.co"), {
    state: "failed",
    cause: "invite threw: offline",
  });
});

Deno.test("the grant calls grant_admin by login id, on the service key", async () => {
  const { send, seen } = recording(200, { status: "approved", already_admin: true });
  const answer = await httpDeps(project, send).grant("uid-2", "admin-uid");
  assertEquals(answer, { ok: true, status: "approved", alreadyAdmin: true });
  assertEquals(seen[0].url, "https://project.test/rest/v1/rpc/grant_admin");
  assertEquals(
    seen[0].init?.body,
    JSON.stringify({ p_user_id: "uid-2", p_decided_by: "admin-uid" }),
  );
  assertEquals(headersOf(0, seen).Authorization, "Bearer service");
});

Deno.test("a missing login and a revoked caller are told apart from a real failure", async () => {
  const noLogin = answering(400, { code: "P0001", message: "grant_admin:no_login" });
  const noLoginAnswer = await httpDeps(project, noLogin).grant("u", "a");
  assertEquals(noLoginAnswer.ok === false && noLoginAnswer.code, "no_login");
  const notAdmin = answering(403, { code: "42501", message: "grant_admin:not_admin" });
  const notAdminAnswer = await httpDeps(project, notAdmin).grant("u", "a");
  assertEquals(notAdminAnswer.ok === false && notAdminAnswer.code, "not_admin");
  const broken = answering(500, { message: "boom" });
  assertEquals(await httpDeps(project, broken).grant("u", "a"), {
    ok: false,
    code: "failed",
    cause: "grant_admin answered 500: boom",
  });
});

Deno.test("a grant answer with no status is a failure, not a granted role", async () => {
  assertEquals(await httpDeps(project, answering(200, {})).grant("u", "a"), {
    ok: false,
    code: "failed",
    cause: "grant_admin answered with no status",
  });
});
