// invite-admin: the endpoint the admin dashboard calls from /admin/admins/.
// The caller's own session decides who is asking, and only an approved admin
// gets any further than the first check.
//
// Every reply carries the CORS headers, because the dashboard is on Cloudflare
// Pages and this is on Supabase: the browser's preflight and the real call are
// both cross-origin.

import { CORS_HEADERS, inviteAdmin } from "./invite.ts";
import { httpDeps, type Project } from "./supabase.ts";

function reply(status: number, body: unknown): Response {
  return new Response(status === 204 ? null : JSON.stringify(body), {
    status,
    headers: { ...CORS_HEADERS, "Content-Type": "application/json" },
  });
}

/** The three values Supabase puts in every function's environment, or null. */
function project(): Project | null {
  // Trimmed here as well as at the header: a secret pasted with a trailing
  // newline must not turn into a mystery failure later.
  const url = (Deno.env.get("SUPABASE_URL") ?? "").trim();
  const anonKey = (Deno.env.get("SUPABASE_ANON_KEY") ?? "").trim();
  const serviceKey = (Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "").trim();
  if (url === "" || anonKey === "" || serviceKey === "") return null;
  return { url, anonKey, serviceKey };
}

/**
 * The cause of a failure, in the body, only when DEBUG_ERRORS=1 is set in the
 * function's own environment. It is never set on a project that is not the test
 * one; without it the body stays generic and the cause goes to the log.
 */
function withCause(body: Record<string, unknown>, cause: string): Record<string, unknown> {
  if ((Deno.env.get("DEBUG_ERRORS") ?? "") !== "1") return body;
  return { ...body, cause: cause.slice(0, 200) };
}

Deno.serve(async (req) => {
  const config = project();
  if (!config) {
    // a missing value is a deployment problem, and it is named as one instead of
    // turning every invite into an unexplained 500
    console.error(
      "invite-admin is not configured: SUPABASE_URL, SUPABASE_ANON_KEY and SUPABASE_SERVICE_ROLE_KEY are all required",
    );
    return reply(500, { error: "not_configured" });
  }
  // Every call leaves one line with the caller and the address: this endpoint can
  // map the customer base one address at a time, so it has to leave a trail. A
  // durable per-caller throttle would need a counter in the database; this is the
  // trail that makes an attempt visible without one.
  const log = (line: string) => console.log(line);
  try {
    const answer = await inviteAdmin(req, httpDeps(config), log);
    // the debug cause rides on a 502 only: it is the answer nobody can explain
    if (answer.status === 502 && typeof answer.body.error === "string") {
      return reply(
        answer.status,
        withCause(answer.body, String(answer.body.cause ?? answer.body.error)),
      );
    }
    return reply(answer.status, answer.body);
  } catch (e) {
    // nothing here carries a token or an address
    const message = (e as Error).message;
    console.error("invite-admin failed:", message);
    return reply(502, withCause({ error: "invite_failed" }, message));
  }
});
