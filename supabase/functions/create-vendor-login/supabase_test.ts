import { assertEquals } from "@std/assert";
import { httpDeps } from "./supabase.ts";

const project = { url: "https://project.test/", anonKey: "anon", serviceKey: "service" };

function answering(status: number, body: unknown = {}): typeof fetch {
  // 204 carries no body, and a Response refuses one
  return () =>
    Promise.resolve(new Response(status === 204 ? null : JSON.stringify(body), { status }));
}

/** Records the calls, so a test can check the url, the key and the token used. */
function recording(status: number, body: unknown = {}) {
  const seen: { url: string; init?: RequestInit }[] = [];
  const send = ((url: string | URL | Request, init?: RequestInit) => {
    seen.push({ url: String(url), init });
    return Promise.resolve(new Response(status === 204 ? null : JSON.stringify(body), { status }));
  }) as typeof fetch;
  return { send, seen };
}

const headersOf = (index: number, seen: { init?: RequestInit }[]) =>
  seen[index].init?.headers as Record<string, string>;

Deno.test("the admin check runs on the caller's token, never the service key", async () => {
  const { send, seen } = recording(200, [{ status: "approved" }]);
  assertEquals(await httpDeps(project, send).isAdmin("caller-jwt", "uid-1"), true);
  assertEquals(seen[0].url.startsWith("https://project.test/rest/v1/user_roles?"), true);
  assertEquals(headersOf(0, seen).Authorization, "Bearer caller-jwt");
  assertEquals(headersOf(0, seen).apikey, "anon");
});

Deno.test("a role check that could not be read is an error, not a no", async () => {
  // a hidden row is a no: the policy would answer the same way
  assertEquals(await httpDeps(project, answering(403)).isAdmin("jwt", "uid"), false);
  assertEquals(await httpDeps(project, answering(200, [])).isAdmin("jwt", "uid"), false);
  // a database that is down is neither yes nor no
  assertEquals(await httpDeps(project, answering(500)).isAdmin("jwt", "uid"), "error");
  const down = (() => Promise.reject(new Error("offline"))) as typeof fetch;
  assertEquals(await httpDeps(project, down).isAdmin("jwt", "uid"), "error");
});

Deno.test("the shop's name and slug are read on the service key, by id", async () => {
  const { send, seen } = recording(200, [{
    name: { ar: "بيتزا", en: "Pizza Corner" },
    slug: "pz",
  }]);
  assertEquals(await httpDeps(project, send).vendor("v-1"), {
    nameEn: "Pizza Corner",
    slug: "pz",
  });
  assertEquals(seen[0].url.includes("id=eq.v-1"), true);
  assertEquals(headersOf(0, seen).Authorization, "Bearer service");
  assertEquals(await httpDeps(project, answering(200, [])).vendor("v-1"), null);
});

Deno.test("an owner row is found on the service key, with the address that runs it", async () => {
  // the second call is the person behind that row
  const seen: { url: string; init?: RequestInit }[] = [];
  const send = ((url: string | URL | Request, init?: RequestInit) => {
    seen.push({ url: String(url), init });
    const body = seen.length === 1 ? [{ user_id: "uid-9" }] : [{ email: "owner@shop.eg" }];
    return Promise.resolve(new Response(JSON.stringify(body), { status: 200 }));
  }) as typeof fetch;
  assertEquals(await httpDeps(project, send).ownerOf("v-1"), {
    state: "owner",
    email: "owner@shop.eg",
  });
  assertEquals(seen[0].url.includes("staff_role=eq.owner"), true);
  assertEquals(seen[1].url.includes("id=eq.uid-9"), true);
  // no owner row is "none", never a failure
  assertEquals(await httpDeps(project, answering(200, [])).ownerOf("v-1"), { state: "none" });
  // a refused read is an error, so nothing is created on a check that did not run
  assertEquals(await httpDeps(project, answering(403)).ownerOf("v-1"), { state: "error" });
  const down = (() => Promise.reject(new Error("offline"))) as typeof fetch;
  assertEquals(await httpDeps(project, down).ownerOf("v-1"), { state: "error" });
});

Deno.test("the login is created confirmed on the admin API, so no confirmation mail is sent", async () => {
  const { send, seen } = recording(200, { id: "uid-2" });
  assertEquals(await httpDeps(project, send).createLogin("a@marketak.internal", "pw-123456789"), {
    state: "created",
    userId: "uid-2",
  });
  assertEquals(seen[0].url, "https://project.test/auth/v1/admin/users");
  assertEquals(seen[0].init?.method, "POST");
  assertEquals(headersOf(0, seen).Authorization, "Bearer service");
  assertEquals(
    seen[0].init?.body,
    JSON.stringify({ email: "a@marketak.internal", password: "pw-123456789", email_confirm: true }),
  );
});

Deno.test("an address that already has a login is the caller's cue for the next number", async () => {
  assertEquals(
    await httpDeps(project, answering(422, { code: "email_exists" })).createLogin("a@b.co", "x"),
    { state: "exists" },
  );
  assertEquals(
    await httpDeps(project, answering(400, { code: "email_exists" })).createLogin("a@b.co", "x"),
    { state: "exists" },
  );
  // the same status with another code is a failure, not a taken address: a 422
  // also covers a weak password and a mailer refusal, and walking past one of
  // those would try the next number for a reason that has nothing to do with it
  const weak = await httpDeps(project, answering(422, { code: "weak_password" })).createLogin(
    "a@b.co",
    "x",
  );
  assertEquals(weak, { state: "failed", cause: "the admin create answered 422 weak_password" });
  const limited = await httpDeps(project, answering(429, { code: "over_request_rate_limit" }))
    .createLogin("a@b.co", "x");
  assertEquals(limited.state, "failed");
  // anything else is a failure with its cause kept for the log
  const failed = await httpDeps(project, answering(500, { code: "unexpected" })).createLogin(
    "a@b.co",
    "x",
  );
  assertEquals(failed.state, "failed");
  // a create that answers no id is a failure: there would be nothing to link
  assertEquals(
    await httpDeps(project, answering(200, {})).createLogin("a@b.co", "x"),
    { state: "failed", cause: "the admin create answered with no id" },
  );
});

Deno.test("the link is made by the caller's own session, so the database checks the role again", async () => {
  const { send, seen } = recording(204);
  assertEquals(await httpDeps(project, send).linkOwner("caller-jwt", "v-1", "a@b.co"), {
    ok: true,
  });
  assertEquals(
    seen[0].url,
    "https://project.test/rest/v1/rpc/admin_assign_vendor_staff_by_email",
  );
  assertEquals(headersOf(0, seen).Authorization, "Bearer caller-jwt");
  assertEquals(headersOf(0, seen).apikey, "anon");
  assertEquals(
    seen[0].init?.body,
    JSON.stringify({ p_vendor_id: "v-1", p_email: "a@b.co", p_staff_role: "owner" }),
  );
});

Deno.test("the database's refusals are told apart: not an admin, no shop, no login, a real failure", async () => {
  const notAdmin = await httpDeps(project, answering(403, { message: "admin only" })).linkOwner(
    "jwt",
    "v-1",
    "a@b.co",
  );
  assertEquals(notAdmin, { ok: false, code: "not_admin" });
  const noShop = await httpDeps(
    project,
    answering(400, { message: "vendor:not_found" }),
  ).linkOwner("jwt", "v-1", "a@b.co");
  assertEquals(noShop, { ok: false, code: "no_vendor" });
  const noLogin = await httpDeps(
    project,
    answering(400, { message: "vendor:user_not_found" }),
  ).linkOwner("jwt", "v-1", "a@b.co");
  assertEquals(noLogin, { ok: false, code: "no_login" });
  const failed = await httpDeps(project, answering(500, { message: "boom" })).linkOwner(
    "jwt",
    "v-1",
    "a@b.co",
  );
  assertEquals(failed.ok, false);
  assertEquals(failed.ok === false && failed.code, "failed");
});

Deno.test("the rollback deletes the login on the service key, and says whether it worked", async () => {
  const { send, seen } = recording(200);
  assertEquals(await httpDeps(project, send).deleteLogin("uid-2"), true);
  assertEquals(seen[0].url, "https://project.test/auth/v1/admin/users/uid-2");
  assertEquals(seen[0].init?.method, "DELETE");
  assertEquals(headersOf(0, seen).Authorization, "Bearer service");
  assertEquals(await httpDeps(project, answering(500)).deleteLogin("uid-2"), false);
});
