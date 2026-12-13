import { assertEquals } from "@std/assert";
import { deleteAccount, type Deps } from "./delete.ts";
import { tokenSubject } from "./token.ts";
import { refusalCode } from "./supabase.ts";

const CUSTOMER = "e1740000-0000-4000-8000-000000000001";
const OTHER = "e1740000-0000-4000-8000-000000000002";

function token(sub: string): string {
  const part = (value: unknown) =>
    btoa(JSON.stringify(value)).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
  return `${part({ alg: "none" })}.${part({ sub })}.sig`;
}

interface Log {
  calls: string[];
  deleted: string[];
}

function fakeDeps(options: {
  caller?: string | null;
  loginExists?: boolean;
  anonymize?: string | null;
  deleteLogin?: boolean;
}): { deps: Deps; log: Log } {
  const log: Log = { calls: [], deleted: [] };
  const deps: Deps = {
    caller: (jwt) => {
      log.calls.push("caller");
      return Promise.resolve(jwt === "" ? null : options.caller ?? null);
    },
    loginExists: (uid) => {
      log.calls.push(`loginExists:${uid}`);
      return Promise.resolve(options.loginExists ?? false);
    },
    anonymize: (_jwt) => {
      log.calls.push("anonymize");
      return Promise.resolve(options.anonymize ?? null);
    },
    deleteLogin: (uid) => {
      log.calls.push("deleteLogin");
      log.deleted.push(uid);
      return Promise.resolve(options.deleteLogin ?? true);
    },
  };
  return { deps, log };
}

function request(init: { method?: string; token?: string; body?: unknown } = {}): Request {
  const headers: Record<string, string> = { "Content-Type": "application/json" };
  if (init.token !== undefined) headers.Authorization = `Bearer ${init.token}`;
  return new Request("https://example.test/functions/v1/delete-account", {
    method: init.method ?? "POST",
    headers,
    body: init.method === "GET" ? undefined : JSON.stringify(init.body ?? {}),
  });
}

Deno.test("anything but a POST is refused", async () => {
  const { deps, log } = fakeDeps({ caller: CUSTOMER });
  const answer = await deleteAccount(request({ method: "GET", token: token(CUSTOMER) }), deps);
  assertEquals(answer.status, 405);
  assertEquals(log.calls, []);
});

Deno.test("a request with no token touches nothing", async () => {
  const { deps, log } = fakeDeps({ caller: CUSTOMER });
  const answer = await deleteAccount(request(), deps);
  assertEquals(answer.status, 401);
  assertEquals(answer.body.error, "not_signed_in");
  assertEquals(log.calls, []);
});

Deno.test("the profile is anonymized before the login is deleted", async () => {
  const { deps, log } = fakeDeps({ caller: CUSTOMER });
  const answer = await deleteAccount(request({ token: token(CUSTOMER) }), deps);
  assertEquals(answer.status, 200);
  assertEquals(answer.body, { deleted: true });
  assertEquals(log.calls, ["caller", "anonymize", "deleteLogin"]);
  assertEquals(log.deleted, [CUSTOMER]);
});

Deno.test("a refusal from the database is passed back and nothing is deleted", async () => {
  const { deps, log } = fakeDeps({ caller: CUSTOMER, anonymize: "active_order" });
  const answer = await deleteAccount(request({ token: token(CUSTOMER) }), deps);
  assertEquals(answer.status, 409);
  assertEquals(answer.body.error, "active_order");
  assertEquals(log.calls, ["caller", "anonymize"]);
});

Deno.test("an account with no profile row still loses its login", async () => {
  // nothing to anonymize and nothing the business keeps, so the refusal is not
  // a reason to leave a login that can still sign in
  const { deps, log } = fakeDeps({ caller: CUSTOMER, anonymize: "profile_missing" });
  const answer = await deleteAccount(request({ token: token(CUSTOMER) }), deps);
  assertEquals(answer.status, 200);
  assertEquals(log.deleted, [CUSTOMER]);
});

Deno.test("a login delete that fails is a retryable failure, never a success", async () => {
  const { deps } = fakeDeps({ caller: CUSTOMER, deleteLogin: false });
  const answer = await deleteAccount(request({ token: token(CUSTOMER) }), deps);
  assertEquals(answer.status, 502);
  assertEquals(answer.body, { error: "login_not_deleted", retryable: true });
});

Deno.test("a retry after a lost answer is a success when the login is already gone", async () => {
  const { deps, log } = fakeDeps({ caller: null, loginExists: false });
  const answer = await deleteAccount(request({ token: token(CUSTOMER) }), deps);
  assertEquals(answer.status, 200);
  assertEquals(answer.body, { deleted: true, already: true });
  assertEquals(log.calls, ["caller", `loginExists:${CUSTOMER}`]);
});

Deno.test("an unconfirmed token whose login still exists is not a success", async () => {
  const { deps } = fakeDeps({ caller: null, loginExists: true });
  const answer = await deleteAccount(request({ token: token(CUSTOMER) }), deps);
  assertEquals(answer.status, 401);
  assertEquals(answer.body.error, "not_signed_in");
});

Deno.test("a token that is not a JWT is not a success either", async () => {
  const { deps, log } = fakeDeps({ caller: null });
  const answer = await deleteAccount(request({ token: "not-a-jwt" }), deps);
  assertEquals(answer.status, 401);
  assertEquals(log.calls, ["caller"]);
});

Deno.test("the deleted login is the one the auth server verified, never one from the body", async () => {
  const { deps, log } = fakeDeps({ caller: CUSTOMER });
  const answer = await deleteAccount(
    request({ token: token(OTHER), body: { user_id: OTHER, sub: OTHER } }),
    deps,
  );
  assertEquals(answer.status, 200);
  assertEquals(log.deleted, [CUSTOMER]);
});

Deno.test("an already anonymized profile still reaches the login delete", async () => {
  // the retry the phone makes when the first login delete did not land: the
  // database answers 'ok' to the repeat (0174) and the login delete runs again
  const { deps, log } = fakeDeps({ caller: CUSTOMER, anonymize: null });
  await deleteAccount(request({ token: token(CUSTOMER) }), deps);
  assertEquals(log.calls, ["caller", "anonymize", "deleteLogin"]);
});

Deno.test("the subject is read from the payload and junk answers null", () => {
  assertEquals(tokenSubject(token(CUSTOMER)), CUSTOMER);
  assertEquals(tokenSubject("not-a-jwt"), null);
  assertEquals(tokenSubject("a.b"), null);
});

Deno.test("the refusal code is the name after the colon", () => {
  assertEquals(refusalCode("delete_my_account:active_order"), "active_order");
  assertEquals(refusalCode("rider:cash_unsettled"), "cash_unsettled");
  assertEquals(refusalCode("something else entirely"), null);
  assertEquals(refusalCode(""), null);
});
