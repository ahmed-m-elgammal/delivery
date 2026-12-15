// invite-admin: the endpoint the admin dashboard calls from /admin/admins/.
// The caller's own session decides who is asking, and only an approved admin
// gets any further than the first check.
//
// JWT verification stays on at the gateway (no --no-verify-jwt in the deploy
// job), and the auth server confirms the token again before anything happens.

import { inviteAdmin } from "./invite.ts";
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
    const answer = await inviteAdmin(req, deps);
    return reply(answer.status, answer.body);
  } catch (e) {
    // nothing here carries a token or an address
    console.error("invite-admin failed:", (e as Error).message);
    return reply(500, { error: "invite_failed" });
  }
});
