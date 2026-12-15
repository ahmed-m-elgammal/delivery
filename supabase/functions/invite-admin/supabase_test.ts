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

Deno.test("a token the auth server confirms gives its uid", async () => {
  const deps = httpDeps(project, answering(200, { id: "uid-1" }));
  assertEquals(await deps.caller("jwt"), "uid-1");
});

Deno.test("a token the auth server refuses gives null", async () => {
  assertEquals(await httpDeps(project, answering(401)).caller("jwt"), null);
});

Deno.test("the admin check runs on the caller's token, never the service key", async () => {
  const { send, seen } = recording(200, [{ status: "approved" }]);
  const deps = httpDeps(project, send);
  assertEquals(await deps.isAdmin("caller-jwt", "uid-1"), true);
  assertEquals(seen.length, 1);
  assertEquals(seen[0].url.startsWith("https://project.test/rest/v1/user_roles?"), true);
  const headers = seen[0].init?.headers as Record<string, string>;
  assertEquals(headers.Authorization, "Bearer caller-jwt");
  assertEquals(headers.apikey, "anon");
  // role admin and status approved: the same question is_admin() asks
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

Deno.test("the invite goes to GoTrue on the service key", async () => {
  const { send, seen } = recording(200, { id: "uid-2" });
  assertEquals(await httpDeps(project, send).invite("new@marketak.test"), "invited");
  assertEquals(seen[0].url, "https://project.test/auth/v1/invite");
  assertEquals(seen[0].init?.method, "POST");
  const headers = seen[0].init?.headers as Record<string, string>;
  assertEquals(headers.Authorization, "Bearer service");
  assertEquals(seen[0].init?.body, JSON.stringify({ email: "new@marketak.test" }));
});

Deno.test("an address that already has a login is not a failure", async () => {
  assertEquals(
    await httpDeps(project, answering(422, { code: "email_exists" })).invite("a@b.co"),
    "exists",
  );
  assertEquals(await httpDeps(project, answering(409)).invite("a@b.co"), "exists");
});

Deno.test("a rate limit or a broken mailer is a failure, not a sent invite", async () => {
  assertEquals(await httpDeps(project, answering(429)).invite("a@b.co"), "failed");
  assertEquals(await httpDeps(project, answering(500)).invite("a@b.co"), "failed");
  const down = (() => Promise.reject(new Error("offline"))) as typeof fetch;
  assertEquals(await httpDeps(project, down).invite("a@b.co"), "failed");
});

Deno.test("the grant calls grant_admin on the service key and reads its row", async () => {
  const { send, seen } = recording(200, { user_id: "uid-2", status: "approved" });
  const answer = await httpDeps(project, send).grant("new@marketak.test", "admin-uid");
  assertEquals(answer, { ok: true, userId: "uid-2", status: "approved" });
  assertEquals(seen[0].url, "https://project.test/rest/v1/rpc/grant_admin");
  assertEquals(
    seen[0].init?.body,
    JSON.stringify({ p_email: "new@marketak.test", p_decided_by: "admin-uid" }),
  );
  const headers = seen[0].init?.headers as Record<string, string>;
  assertEquals(headers.Authorization, "Bearer service");
});

Deno.test("a missing login is told apart from a real failure", async () => {
  const noLogin = answering(400, { code: "P0001", message: "grant_admin:no_login" });
  assertEquals(await httpDeps(project, noLogin).grant("a@b.co", "u"), {
    ok: false,
    code: "no_login",
  });
  const broken = answering(500, { message: "boom" });
  assertEquals(await httpDeps(project, broken).grant("a@b.co", "u"), { ok: false, code: "failed" });
});

Deno.test("a grant answer with no row is a failure, not a granted role", async () => {
  assertEquals(await httpDeps(project, answering(200, {})).grant("a@b.co", "u"), {
    ok: false,
    code: "failed",
  });
});
