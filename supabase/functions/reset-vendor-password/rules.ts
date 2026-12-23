// The rules this function enforces, out of the call order so each one can be
// tested on its own: what a password has to look like, and the header the
// caller's session arrives in.
//
// They are written out here rather than imported from create-vendor-login on
// purpose: each function is deployed on its own (one job per function in
// .github/workflows/deploy-functions.yml, one directory), so a function that
// reached into a sibling's files would break the moment only this one is
// deployed. The two copies say the same thing, and the shape they check is the
// auth server's, not a preference of either screen.

/**
 * The dashboard is served from Cloudflare Pages, the function from Supabase, so
 * every call is cross-origin and the browser's preflight must be answered.
 *
 * `*` is deliberate and safe here, for the same reason as create-vendor-login:
 * this endpoint reads no cookie, so there is no ambient credential a hostile
 * page could ride. The credential is the Authorization header, and the admin
 * check runs server-side.
 */
export const CORS_HEADERS: Record<string, string> = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Access-Control-Max-Age": "86400",
};

/**
 * The password the dashboard generated and the admin is looking at. Only its
 * shape is checked here: the admin reads this one out loud or hands the screen
 * over, so it is his to choose, and the auth server has the last word on what it
 * accepts.
 *
 * Letters and digits, and no whitespace: a password is handed over by voice or
 * off a screen, and a space in it is the character that gets lost first. The
 * dashboard generates one that already meets this (vendor-login.ts), so this is
 * the line that refuses anything else - including a reset asked for with a
 * password nobody can read out.
 */
export function passwordProblem(value: string): boolean {
  if (value.length < 12 || value.length > 72) return true;
  if (/\s/.test(value)) return true;
  return !/[A-Za-z]/.test(value) || !/[0-9]/.test(value);
}

/** The token in an Authorization header, or null when there is none. */
export function bearerToken(req: Request): string | null {
  const header = req.headers.get("Authorization") ?? "";
  const match = /^Bearer\s+(.+)$/i.exec(header.trim());
  return match ? match[1].trim() : null;
}
