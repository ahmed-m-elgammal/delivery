// The rules this function enforces, out of the call order so each one can be
// tested on its own: what an address is made of, what a password has to look
// like, and the header the caller's session arrives in.

/**
 * The dashboard is served from Cloudflare Pages, the function from Supabase, so
 * every call is cross-origin and the browser's preflight must be answered.
 *
 * `*` is deliberate and safe here, for the same reason as invite-admin: this
 * endpoint reads no cookie, so there is no ambient credential a hostile page
 * could ride. The credential is the Authorization header, and the admin check
 * runs server-side.
 */
export const CORS_HEADERS: Record<string, string> = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Access-Control-Max-Age": "86400",
};

/**
 * The domain every shop login lives on. Deliberate and permanent: `internal` is
 * reserved and cannot be bought, so no confirmation, invite or reset can ever
 * leave this project for one of these addresses, and the project's own mail
 * settings stay exactly as they are.
 */
export const INTERNAL_DOMAIN = "marketak.internal";

/** The longest local part an address may have (RFC 5321). */
const MAX_LOCAL = 64;

/**
 * The address's local part from the shop's English name: lowercase, spaces and
 * punctuation to underscores, runs of them collapsed, ends trimmed. Accents are
 * folded first, so "Café" is `cafe` and not `caf`.
 *
 * A name that leaves nothing behind - one written in Arabic, or all
 * punctuation - falls back to the shop's slug, which the database has already
 * checked is lowercase letters, digits and dashes. Both empty means `vendor`.
 */
export function localPart(nameEn: string, slug: string): string {
  const folded = nameEn.normalize("NFD").replace(/[\u0300-\u036f]/g, "");
  let local = folded.toLowerCase().replace(/[^a-z0-9]+/g, "_").replace(/^_+|_+$/g, "");
  if (local.length < 2) {
    local = slug.toLowerCase().replace(/[^a-z0-9]+/g, "_").replace(/^_+|_+$/g, "");
  }
  if (local.length < 2) local = "vendor";
  return local.slice(0, MAX_LOCAL);
}

/**
 * The address for one attempt: the name itself first, then the same name with a
 * number, `_2`, `_3`, so a shop whose address is taken still gets one an admin
 * can read out.
 */
export function addressFor(local: string, attempt: number): string {
  if (attempt === 0) return `${local}@${INTERNAL_DOMAIN}`;
  const suffix = `_${attempt + 1}`;
  return `${local.slice(0, MAX_LOCAL - suffix.length)}${suffix}@${INTERNAL_DOMAIN}`;
}

/**
 * How many addresses one shop may try before the answer is "no address". Ten is
 * well past the point where a number is easier to read out than a new name.
 */
export const MAX_ATTEMPTS = 10;

/**
 * The password the dashboard generated and the admin is looking at. Only its
 * shape is checked here: the admin reads this one out loud, so it is his to
 * choose, and the auth server has the last word on what it accepts.
 *
 * Letters and digits, and no whitespace: a password is handed over by voice or
 * off a screen, and a space in it is the character that gets lost first. The
 * dashboard generates one that already meets this (vendor-login.ts), so this is
 * the line that refuses anything else.
 */
export function passwordProblem(value: string): boolean {
  if (value.length < 12 || value.length > 72) return true;
  if (/\s/.test(value)) return true;
  return !/[A-Za-z]/.test(value) || !/[0-9]/.test(value);
}

/** Something before the @, something after it, and a dot in the domain. */
export function looksLikeEmail(value: string): boolean {
  return /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(value.trim());
}

/** The token in an Authorization header, or null when there is none. */
export function bearerToken(req: Request): string | null {
  const header = req.headers.get("Authorization") ?? "";
  const match = /^Bearer\s+(.+)$/i.exec(header.trim());
  return match ? match[1].trim() : null;
}
