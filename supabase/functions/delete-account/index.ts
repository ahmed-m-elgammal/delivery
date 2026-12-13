// delete-account: the endpoint the app calls when a customer deletes their
// account. It anonymizes the profile and then removes the Google or Apple
// login, so the person cannot sign in again and the order and ledger rows the
// business keeps still have a row to point at.
//
// The customer's own token decides whose account is deleted: this function
// takes no user id from the body. JWT verification stays on at the gateway, and
// the auth server confirms the token again before anything is deleted.

import { deleteAccount } from "./delete.ts";
import { httpDeps } from "./supabase.ts";

function reply(status: number, body: unknown): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

Deno.serve(async (req) => {
  const deps = httpDeps({
    url: Deno.env.get("SUPABASE_URL")!,
    anonKey: Deno.env.get("SUPABASE_ANON_KEY")!,
    serviceKey: Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
  });
  try {
    const answer = await deleteAccount(req, deps);
    return reply(answer.status, answer.body);
  } catch (e) {
    // nothing here carries a token or an address, and the phone may retry
    console.error("delete-account failed:", (e as Error).message);
    return reply(500, { error: "delete_failed" });
  }
});
