// remove-vendor: the endpoint the admin dashboard calls to remove a shop.
//
// The caller's own session decides who is asking, and only an approved admin
// gets past the first check. The shop is removed by admin_remove_vendor on that
// same token; the login the shop was run on is deleted here, with the service
// role, after the shop is gone (0238).

import { CORS_HEADERS, removeVendor } from "./remove.ts";
import { httpDeps, type Project } from "./supabase.ts";

function reply(status: number, body: unknown): Response {
  return new Response(status === 204 ? null : JSON.stringify(body), {
    status,
    headers: { ...CORS_HEADERS, "Content-Type": "application/json" },
  });
}

/** The three values Supabase puts in every function's environment, or null. */
function project(): Project | null {
  const url = (Deno.env.get("SUPABASE_URL") ?? "").trim();
  const anonKey = (Deno.env.get("SUPABASE_ANON_KEY") ?? "").trim();
  const serviceKey = (Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "").trim();
  if (url === "" || anonKey === "" || serviceKey === "") return null;
  return { url, anonKey, serviceKey };
}

Deno.serve(async (req) => {
  const config = project();
  if (!config) {
    console.error(
      "remove-vendor is not configured: SUPABASE_URL, SUPABASE_ANON_KEY and SUPABASE_SERVICE_ROLE_KEY are all required",
    );
    return reply(500, { error: "not_configured" });
  }
  // One line per call naming the caller and the shop: this endpoint deletes a
  // login, so it has to leave a trail.
  const log = (line: string) => console.log(line);
  try {
    const answer = await removeVendor(req, httpDeps(config), log);
    return reply(answer.status, answer.body);
  } catch (e) {
    // nothing here carries a key or an address; the cause goes to the log only
    console.error("remove-vendor failed:", (e as Error).message);
    return reply(500, { error: "remove_failed" });
  }
});
