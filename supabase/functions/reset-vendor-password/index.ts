// reset-vendor-password: the endpoint the admin dashboard calls from a shop's
// Manage sheet. The caller's own session decides who is asking, and only an
// approved admin gets any further than the first check.
//
// Every reply carries the CORS headers, because the dashboard is on Cloudflare
// Pages and this is on Supabase: the browser's preflight and the real call are
// both cross-origin.

import { CORS_HEADERS } from "./rules.ts";
import { resetVendorPassword } from "./reset.ts";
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

Deno.serve(async (req) => {
  const config = project();
  if (!config) {
    // a missing value is a deployment problem, and it is named as one instead of
    // turning every reset into an unexplained 500
    console.error(
      "reset-vendor-password is not configured: SUPABASE_URL, SUPABASE_ANON_KEY and SUPABASE_SERVICE_ROLE_KEY are all required",
    );
    return reply(500, { error: "not_configured" });
  }
  // One line per call naming the caller and the shop: this endpoint changes a
  // password on another account, so it has to leave a trail. The password is
  // never in a log line.
  const log = (line: string) => console.log(line);
  try {
    const answer = await resetVendorPassword(req, httpDeps(config), log);
    return reply(answer.status, answer.body);
  } catch (e) {
    // nothing here carries a key, an address or a password; the cause goes to
    // the log only
    console.error("reset-vendor-password failed:", (e as Error).message);
    return reply(500, { error: "reset_failed" });
  }
});
