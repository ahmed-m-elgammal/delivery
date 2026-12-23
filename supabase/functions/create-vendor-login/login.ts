// create-vendor-login: adding a vendor in the admin dashboard also makes that
// shop's login, in the same action, already confirmed, and links it as the
// shop owner.
//
// Why it is a function and not a button: creating a login needs the project's
// service_role key, and a browser must never hold one. The dashboard sends the
// signed-in admin's own session here, this function asks the auth server who
// that is, asks user_roles whether they are an approved admin - the same
// question is_admin() answers - and only then does it create anything.
//
// Two things this function is built around:
//   * No mail, ever. The address is on marketak.internal, a reserved internal
//     domain nobody can buy, and the login is created confirmed, so the
//     project's own "Confirm email" switch stays on and no confirmation is
//     attempted. Nothing is turned off project-wide for this.
//   * No login without a shop. The shop is created first, by the dashboard's
//     own admin_create_vendor call; if the link then fails, the login that was
//     just made is deleted again rather than left behind with nothing to run.
//
// The logic lives here with its calls injected, so the whole order can be
// tested without a network (login_test.ts). supabase.ts is the real thing,
// and rules.ts holds the address, password and header rules it applies.

import {
  addressFor,
  bearerToken,
  localPart,
  looksLikeEmail,
  MAX_ATTEMPTS,
  passwordProblem,
} from "./rules.ts";

/** What the address is built from: the shop's own row, read on the service key. */
export interface VendorFacts {
  nameEn: string;
  slug: string;
}

export type CreateAnswer =
  | { state: "created"; userId: string }
  /** A login already holds that address: the caller tries the next number. */
  | { state: "exists" }
  /** `cause` goes to the function log, never to the browser. */
  | { state: "failed"; cause: string };

/** Whether the shop already has an owner, read before anything is created. */
export type OwnerAnswer =
  | { state: "none" }
  /** An owner row exists; `email` is null when that login has no address on file. */
  | { state: "owner"; email: string | null }
  /** The read failed. Nothing is created: a second login must not slip past a failed check. */
  | { state: "error" };

export type LinkAnswer =
  | { ok: true }
  /** `cause` goes to the function log, never to the browser. */
  | { ok: false; code: "not_admin" | "no_login" | "no_vendor" | "failed"; cause?: string };

/** What this function needs from the outside world, one call per step. */
export interface Deps {
  /** The uid the auth server itself confirms for this token, or null. */
  caller(jwt: string): Promise<string | null>;
  /** Whether user_roles says this uid holds an approved admin role. */
  isAdmin(jwt: string, uid: string): Promise<boolean>;
  /** The shop's English name and slug, read on the service key. */
  vendor(vendorId: string): Promise<VendorFacts | null>;
  /** Whether the shop already has an owner login. */
  ownerOf(vendorId: string): Promise<OwnerAnswer>;
  /** Creates a login already confirmed, with this password. No mail is sent. */
  createLogin(email: string, password: string): Promise<CreateAnswer>;
  /** admin_assign_vendor_staff_by_email in the database, on the caller's token. */
  linkOwner(jwt: string, vendorId: string, email: string): Promise<LinkAnswer>;
  /** Takes a login this call just made back out again. */
  deleteLogin(userId: string): Promise<boolean>;
}

/** Every call leaves a line naming the caller and the shop. Never the password. */
export type Log = (line: string) => void;

export interface Answer {
  status: number;
  body: Record<string, unknown>;
}

/** The link's answer, turned into the reply the screen words. */
function linkReply(linked: LinkAnswer, log: Log): Answer {
  if (linked.ok) return { status: 200, body: {} };
  if (linked.cause) log(`create-vendor-login: the link call failed: ${linked.cause}`);
  if (linked.code === "not_admin") return { status: 403, body: { error: "not_admin" } };
  if (linked.code === "no_vendor") return { status: 409, body: { error: "no_vendor" } };
  return { status: 409, body: { error: "no_login" } };
}

/** Linking an address the admin named, instead of making a second login. */
async function linkExisting(
  jwt: string,
  vendorId: string,
  email: string,
  deps: Deps,
  log: Log,
): Promise<Answer> {
  const linked = await deps.linkOwner(jwt, vendorId, email);
  if (!linked.ok && linked.code === "failed") {
    return { status: 502, body: { error: "link_failed" } };
  }
  const answer = linkReply(linked, log);
  if (answer.status !== 200) return answer;
  log(`create-vendor-login: linked the existing login ${email} to ${vendorId}`);
  return { status: 200, body: { status: "linked", email } };
}

/**
 * Creates the login, links it, and takes the login back out if the link fails.
 * The loop is the address rule: the name first, then the name with a number.
 */
async function createAndLink(
  jwt: string,
  vendorId: string,
  facts: VendorFacts,
  password: string,
  deps: Deps,
  log: Log,
): Promise<Answer> {
  const local = localPart(facts.nameEn, facts.slug);
  for (let attempt = 0; attempt < MAX_ATTEMPTS; attempt += 1) {
    const email = addressFor(local, attempt);
    const made = await deps.createLogin(email, password);
    if (made.state === "exists") continue;
    if (made.state === "failed") {
      log(`create-vendor-login: the login call failed for ${email}: ${made.cause}`);
      return { status: 502, body: { error: "create_failed" } };
    }
    const linked = await deps.linkOwner(jwt, vendorId, email);
    if (linked.ok) {
      log(`create-vendor-login: made the login ${email} for ${vendorId}`);
      return { status: 200, body: { status: "created", email } };
    }
    // The shop exists and the login does not point at it. Take the login back
    // out: an account nobody can use is worse than no account, because the
    // address it holds is then taken too.
    const removed = await deps.deleteLogin(made.userId);
    if (linked.cause) log(`create-vendor-login: the link call failed: ${linked.cause}`);
    if (!removed) {
      log(`create-vendor-login: the link failed and ${email} was left in place`);
      return { status: 502, body: { error: "link_failed_login_kept", email } };
    }
    log(`create-vendor-login: the link failed and ${email} was removed again`);
    return { status: 502, body: { error: "link_failed" } };
  }
  return { status: 409, body: { error: "no_address" } };
}

export async function createVendorLogin(
  req: Request,
  deps: Deps,
  log: Log = () => {},
): Promise<Answer> {
  if (req.method === "OPTIONS") return { status: 204, body: {} };
  if (req.method !== "POST") return { status: 405, body: { error: "method_not_allowed" } };

  const jwt = bearerToken(req);
  if (!jwt) return { status: 401, body: { error: "missing_session" } };

  // Who is asking. A call that fails is not a token that is refused, and the
  // screen words the two apart: 401 would tell the admin their session is bad
  // when the function could not reach the auth server at all.
  let caller: string | null;
  try {
    caller = await deps.caller(jwt);
  } catch (e) {
    log(`create-vendor-login: the auth server call failed: ${(e as Error).message}`);
    return { status: 502, body: { error: "auth_unreachable" } };
  }
  if (!caller) return { status: 401, body: { error: "bad_session" } };

  // The one gate. Not an admin means nothing else happens: no login, no link.
  if (!(await deps.isAdmin(jwt, caller))) {
    return { status: 403, body: { error: "not_admin" } };
  }

  let body: { vendor_id?: unknown; password?: unknown; existing_email?: unknown };
  try {
    body = (await req.json()) as typeof body;
  } catch {
    return { status: 400, body: { error: "bad_body" } };
  }
  const vendorId = typeof body.vendor_id === "string" ? body.vendor_id.trim() : "";
  if (vendorId === "") return { status: 400, body: { error: "bad_vendor" } };
  const existingEmail = typeof body.existing_email === "string"
    ? body.existing_email.trim().toLowerCase()
    : "";

  // The admin named a login that already exists: link that one. No second login
  // is made and no password is needed.
  if (existingEmail !== "") {
    if (!looksLikeEmail(existingEmail)) return { status: 400, body: { error: "bad_email" } };
    return linkExisting(jwt, vendorId, existingEmail, deps, log);
  }

  const password = typeof body.password === "string" ? body.password : "";
  if (passwordProblem(password)) return { status: 400, body: { error: "bad_password" } };

  const facts = await deps.vendor(vendorId);
  if (!facts) return { status: 404, body: { error: "vendor_not_found" } };

  // A shop that already has an owner is not given a second one. The check fails
  // closed: an unreadable answer creates nothing.
  const owner = await deps.ownerOf(vendorId);
  if (owner.state === "error") return { status: 502, body: { error: "owner_check_failed" } };
  if (owner.state === "owner") {
    log(`create-vendor-login: ${vendorId} already has an owner, asked by ${caller}`);
    return { status: 409, body: { error: "owner_exists", email: owner.email } };
  }

  return createAndLink(jwt, vendorId, facts, password, deps, log);
}
