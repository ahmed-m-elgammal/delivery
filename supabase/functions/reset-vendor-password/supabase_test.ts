import { assertEquals } from "@std/assert";
import { httpDeps, type Project } from "./supabase.ts";

const PROJECT: Project = {
  url: "https://project.supabase.co",
  anonKey: "anon-key",
  serviceKey: "service-key",
};

interface Call {
  url: string;
  method: string;
  headers: Record<string, string>;
  body: string;
}

/** A fetch that answers from a list, and records what it was asked. */
function fakeFetch(answers: Array<() => Response>) {
  const calls: Call[] = [];
  const send = ((input: string | URL | Request, init?: RequestInit) => {
    const headers: Record<string, string> = {};
    new Headers(init?.headers ?? {}).forEach((value, key) => {
      headers[key] = value;
    });
    calls.push({
      url: String(input),
      method: init?.method ?? "GET",
      headers,
      body: typeof init?.body === "string" ? init.body : "",
    });
    const next = answers.shift();
    if (!next) throw new Error("no answer left");
    return Promise.resolve(next());
  }) as typeof fetch;
  return { send, calls };
}

const json = (status: number, body: unknown) => () =>
  new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });
const empty = (status: number) => () => new Response(null, { status });

Deno.test("the caller is whoever the auth server confirms, and a refused token is nobody", async () => {
  const { send, calls } = fakeFetch([json(200, { id: "user-1" })]);
  const deps = httpDeps(PROJECT, send);
  assertEquals(await deps.caller("jwt-1"), "user-1");
  assertEquals(calls[0].url, "https://project.supabase.co/auth/v1/user");
  assertEquals(calls[0].headers.authorization, "Bearer jwt-1");

  const refused = fakeFetch([empty(401)]);
  assertEquals(await httpDeps(PROJECT, refused.send).caller("jwt-1"), null);

  // the auth server not answering is thrown, not read as "nobody"
  const broken = fakeFetch([empty(500)]);
  let threw = false;
  try {
    await httpDeps(PROJECT, broken.send).caller("jwt-1");
  } catch {
    threw = true;
  }
  assertEquals(threw, true);
});

Deno.test("the admin check asks on the caller's own token, and an unreadable answer is not a no", async () => {
  const yes = fakeFetch([json(200, [{ status: "approved" }])]);
  assertEquals(await httpDeps(PROJECT, yes.send).isAdmin("jwt-1", "user-1"), true);
  assertEquals(yes.calls[0].headers.authorization, "Bearer jwt-1");
  assertEquals(yes.calls[0].url.includes("role=eq.admin"), true);
  assertEquals(yes.calls[0].url.includes("status=eq.approved"), true);

  const no = fakeFetch([json(200, [])]);
  assertEquals(await httpDeps(PROJECT, no.send).isAdmin("jwt-1", "user-1"), false);

  const hidden = fakeFetch([empty(403)]);
  assertEquals(await httpDeps(PROJECT, hidden.send).isAdmin("jwt-1", "user-1"), false);

  const down = fakeFetch([empty(500)]);
  assertEquals(await httpDeps(PROJECT, down.send).isAdmin("jwt-1", "user-1"), "error");

  const threw = fakeFetch([() => {
    throw new Error("offline");
  }]);
  assertEquals(await httpDeps(PROJECT, threw.send).isAdmin("jwt-1", "user-1"), "error");
});

Deno.test("the owner is read on the service key: the shop, then its owner, then the address", async () => {
  const { send, calls } = fakeFetch([
    json(200, [{ id: "v-1" }]),
    json(200, [{ user_id: "user-1" }]),
    json(200, [{ email: "rokna@marketak.internal" }]),
  ]);
  const owner = await httpDeps(PROJECT, send).ownerOf("v-1");
  assertEquals(owner, { state: "owner", userId: "user-1", email: "rokna@marketak.internal" });
  assertEquals(calls[0].url.includes("/rest/v1/vendors?"), true);
  assertEquals(calls[1].url.includes("staff_role=eq.owner"), true);
  assertEquals(calls[2].headers.authorization, "Bearer service-key");
});

Deno.test("a shop that is not there is its own answer, and no login is read for it", async () => {
  const { send, calls } = fakeFetch([json(200, [])]);
  assertEquals(await httpDeps(PROJECT, send).ownerOf("v-1"), { state: "no_vendor" });
  assertEquals(calls.length, 1);
});

Deno.test("a shop with no owner row is 'none', and a failed read is not", async () => {
  const none = fakeFetch([json(200, [{ id: "v-1" }]), json(200, [])]);
  assertEquals(await httpDeps(PROJECT, none.send).ownerOf("v-1"), { state: "none" });

  const failed = fakeFetch([json(200, [{ id: "v-1" }]), empty(500)]);
  assertEquals(await httpDeps(PROJECT, failed.send).ownerOf("v-1"), { state: "error" });

  const shopFailed = fakeFetch([empty(500)]);
  assertEquals(await httpDeps(PROJECT, shopFailed.send).ownerOf("v-1"), { state: "error" });
});

Deno.test("a missing address is not a reason to refuse: the owner is still the owner", async () => {
  const { send } = fakeFetch([
    json(200, [{ id: "v-1" }]),
    json(200, [{ user_id: "user-1" }]),
    empty(500),
  ]);
  assertEquals(await httpDeps(PROJECT, send).ownerOf("v-1"), {
    state: "owner",
    userId: "user-1",
    email: null,
  });
});

Deno.test("the password is set on the auth admin API, and only the password is sent", async () => {
  const { send, calls } = fakeFetch([json(200, { id: "user-1" })]);
  assertEquals(await httpDeps(PROJECT, send).setPassword("user-1", "Kx7mQp2rTv9wZd4n"), {
    ok: true,
  });
  assertEquals(calls[0].url, "https://project.supabase.co/auth/v1/admin/users/user-1");
  assertEquals(calls[0].method, "PUT");
  assertEquals(calls[0].headers.authorization, "Bearer service-key");
  assertEquals(JSON.parse(calls[0].body), { password: "Kx7mQp2rTv9wZd4n" });
});

Deno.test("a login the auth server no longer has is 'gone', and a refusal carries its cause", async () => {
  const gone = fakeFetch([empty(404)]);
  assertEquals(await httpDeps(PROJECT, gone.send).setPassword("user-1", "Kx7mQp2rTv9wZd4n"), {
    ok: false,
    code: "gone",
  });

  const weak = fakeFetch([json(422, { error_code: "weak_password" })]);
  const answer = await httpDeps(PROJECT, weak.send).setPassword("user-1", "Kx7mQp2rTv9wZd4n");
  assertEquals(answer.ok, false);
  assertEquals(answer.ok === false && answer.code, "failed");
  assertEquals(answer.ok === false && String(answer.cause).includes("weak_password"), true);

  const broke = fakeFetch([() => {
    throw new Error("offline");
  }]);
  const threw = await httpDeps(PROJECT, broke.send).setPassword("user-1", "Kx7mQp2rTv9wZd4n");
  assertEquals(threw.ok, false);
});

Deno.test("the audit row is written by the caller's own token, not the service key", async () => {
  const { send, calls } = fakeFetch([json(200, {})]);
  assertEquals(await httpDeps(PROJECT, send).recordReset("jwt-1", "v-1", "user-1"), { ok: true });
  assertEquals(
    calls[0].url,
    "https://project.supabase.co/rest/v1/rpc/admin_record_vendor_password_reset",
  );
  assertEquals(calls[0].headers.authorization, "Bearer jwt-1");
  assertEquals(JSON.parse(calls[0].body), { p_vendor_id: "v-1", p_user_id: "user-1" });
});

Deno.test("the record call's refusals are read by their own words", async () => {
  const notAdmin = fakeFetch([json(403, { code: "42501", message: "admin only" })]);
  assertEquals(await httpDeps(PROJECT, notAdmin.send).recordReset("jwt-1", "v-1", "user-1"), {
    ok: false,
    code: "not_admin",
  });

  const notOwner = fakeFetch([json(400, { message: "vendor:not_owner" })]);
  assertEquals(await httpDeps(PROJECT, notOwner.send).recordReset("jwt-1", "v-1", "user-1"), {
    ok: false,
    code: "no_owner",
  });

  const noShop = fakeFetch([json(400, { message: "vendor:not_found" })]);
  assertEquals(await httpDeps(PROJECT, noShop.send).recordReset("jwt-1", "v-1", "user-1"), {
    ok: false,
    code: "no_vendor",
  });

  const broke = fakeFetch([empty(500)]);
  const answer = await httpDeps(PROJECT, broke.send).recordReset("jwt-1", "v-1", "user-1");
  assertEquals(answer.ok, false);
  assertEquals(answer.ok === false && answer.code, "failed");
});
