import { assertEquals, assertRejects } from "@std/assert";
import { httpDeps, refusalCode } from "./supabase.ts";

const project = { url: "https://project.test", anonKey: "anon", serviceKey: "service" };

function answering(status: number, body: unknown = {}): typeof fetch {
  return () =>
    Promise.resolve(
      new Response(JSON.stringify(body), {
        status,
        headers: { "Content-Type": "application/json" },
      }),
    );
}

Deno.test("a token the auth server confirms gives its uid", async () => {
  const deps = httpDeps(project, answering(200, { id: "uid-1" }));
  assertEquals(await deps.caller("jwt"), "uid-1");
});

Deno.test("a token the auth server refuses gives null", async () => {
  const deps = httpDeps(project, answering(401, { message: "invalid JWT" }));
  assertEquals(await deps.caller("jwt"), null);
});

Deno.test("only a 404 means the login is gone", async () => {
  assertEquals(await httpDeps(project, answering(404)).loginExists("uid"), false);
  assertEquals(await httpDeps(project, answering(200, { id: "uid" })).loginExists("uid"), true);
  // a broken admin call must never be read as a deletion
  assertEquals(await httpDeps(project, answering(500)).loginExists("uid"), true);
});

Deno.test("a database refusal answers its code, not the server's prose", async () => {
  const deps = httpDeps(
    project,
    answering(400, { code: "P0001", message: "delete_my_account:active_order" }),
  );
  assertEquals(await deps.anonymize("jwt"), "active_order");
});

Deno.test("a database answer we cannot read is a failure, never a success", async () => {
  const deps = httpDeps(project, answering(500, {}));
  await assertRejects(() => deps.anonymize("jwt"), Error);
});

Deno.test("a network failure is never read as a deletion", async () => {
  const broken: typeof fetch = () => Promise.reject(new Error("connection reset"));
  assertEquals(await httpDeps(project, broken).loginExists("uid"), true);
  assertEquals(await httpDeps(project, broken).deleteLogin("uid"), false);
});

Deno.test("the login delete counts a 404 as done and a 500 as not", async () => {
  assertEquals(await httpDeps(project, answering(200, {})).deleteLogin("uid"), true);
  assertEquals(await httpDeps(project, answering(404)).deleteLogin("uid"), true);
  assertEquals(await httpDeps(project, answering(500)).deleteLogin("uid"), false);
});

Deno.test("the service key is sent to the admin calls and never the anon key", async () => {
  const seen: string[] = [];
  const spy: typeof fetch = (_input, init) => {
    const headers = new Headers(init?.headers);
    seen.push(`${headers.get("apikey")} ${headers.get("Authorization")}`);
    return Promise.resolve(new Response("{}", { status: 200 }));
  };
  const deps = httpDeps(project, spy);
  await deps.deleteLogin("uid");
  await deps.loginExists("uid");
  assertEquals(seen, [
    "service Bearer service",
    "service Bearer service",
  ]);
});

Deno.test("the refusal code is read after the colon", () => {
  assertEquals(refusalCode("rider:cash_unsettled"), "cash_unsettled");
  assertEquals(refusalCode("delete_my_account:active_order"), "active_order");
  // no code to name: the caller answers its own failure instead
  assertEquals(refusalCode("nonsense"), null);
  assertEquals(refusalCode("permission denied for function delete_my_account"), null);
  assertEquals(refusalCode(""), null);
});
