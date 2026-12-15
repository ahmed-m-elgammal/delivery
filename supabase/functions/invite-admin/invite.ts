// invite-admin: an existing admin invites a new admin by email, and the role is
// granted on the spot.
//
// The rule this function exists for: creating a login needs the service_role
// key, and a browser must never hold one. So the dashboard sends the admin's own
// session here, this function asks the auth server who that is, asks user_roles
// whether they are an approved admin - the same question is_admin() answers - and
// only then does it invite and grant. Everyone else is refused before anything
// is created.
//
// Two steps, because an address that already has a login is not an invite:
//   1. POST {email}            - a new address is invited and granted.
//                                An address that already has a login answers 409
//                                with that account's name, and nothing is written.
//   2. POST {email, confirm_user_id}
//                              - the admin has seen whose account it is and said
//                                yes; that account is granted.
// A typo that matches a customer therefore cannot promote anyone from one click.
//
// The logic lives here with its calls injected, so the whole order can be tested
// without a network (invite_test.ts). supabase.ts is the real thing.

/** What this function needs from the outside world, one call per step. */
export interface Deps {
  /** The uid the auth server itself confirms for this token, or null. */
  caller(jwt: string): Promise<string | null>;
  /** Whether user_roles says this uid holds an approved admin role. */
  isAdmin(jwt: string, uid: string): Promise<boolean>;
  /** The login that holds this address, if one does: for the second-step question. */
  findLogin(email: string): Promise<{ userId: string; name: string | null } | null>;
  /** Whether that login already holds the admin role, on the service key. */
  isAdminUser(userId: string): Promise<boolean>;
  /** When the login was created and whether it has ever been confirmed or used. */
  loginState(jwt: string, userId: string): Promise<LoginState>;
  /** Sends the GoTrue invite and answers with the login it created. */
  invite(email: string): Promise<InviteAnswer>;
  /** grant_admin() in the database, on the service key. */
  grant(userId: string, decidedBy: string): Promise<GrantAnswer>;
}

/** The auth server's own record of a login, read on the caller's token. */
export interface LoginState {
  createdAt: string | null;
  /** True when the login has never been confirmed and never been signed in. */
  neverSignedIn: boolean;
}

export type InviteAnswer =
  | { state: "invited"; userId: string }
  /** The address already has a login, so no invite was sent. */
  | { state: "exists" }
  /** The project's own mailer refused: its per-hour limit, or an address it will not send to. */
  | { state: "rate_limited" }
  | { state: "address_not_authorized" }
  /** `cause` goes to the function log, never to the browser. */
  | { state: "failed"; cause: string };

export type GrantAnswer =
  | { ok: true; status: string; alreadyAdmin: boolean }
  /** `cause` goes to the function log, never to the browser. */
  | { ok: false; code: "no_login" | "not_admin" | "failed"; cause?: string };

/** Every call leaves a line naming the caller and the address: enumeration has to leave a trail. */
export type Log = (line: string) => void;

export interface Answer {
  status: number;
  body: Record<string, unknown>;
}

/**
 * The dashboard is served from Cloudflare Pages, the function from Supabase, so
 * every call is cross-origin and the browser's preflight must be answered.
 *
 * `*` is deliberate and safe here: this endpoint reads no cookie, so there is no
 * ambient credential a hostile page could ride. The credential is the
 * Authorization header, which a page can only hold if the person signed in
 * there, and the second gate (user_roles says admin) runs server-side.
 */
export const CORS_HEADERS: Record<string, string> = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Access-Control-Max-Age": "86400",
};

/**
 * The address rule this feature has: something before the @, something after it,
 * and a dot in the domain. No domain rule - admins and vendors are staff, not
 * customers, and marketak.com is not ours.
 */
export function looksLikeEmail(value: string): boolean {
  return /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(value.trim());
}

/** The token in an Authorization header, or null when there is none. */
export function bearerToken(req: Request): string | null {
  const header = req.headers.get("Authorization") ?? "";
  const match = /^Bearer\s+(.+)$/i.exec(header.trim());
  return match ? match[1].trim() : null;
}

/** The grant's answer, turned into the reply the screen words. */
function grantReply(
  email: string,
  granted: GrantAnswer,
  invited: boolean,
  log: Log,
): Answer {
  if (!granted.ok) {
    if (granted.cause) log(`invite-admin: the grant call failed: ${granted.cause}`);
    if (granted.code === "not_admin") return { status: 403, body: { error: "not_admin" } };
    return {
      status: granted.code === "no_login" ? 409 : 502,
      body: {
        error: granted.code === "no_login" ? "no_login" : "grant_failed",
        invited,
      },
    };
  }
  // The row came back from the database: if it is not approved, the grant did
  // not do what it says, and the screen must not be told it did.
  if (granted.status !== "approved") {
    return { status: 502, body: { error: "grant_failed", invited } };
  }
  return {
    status: 200,
    body: {
      email,
      role: "admin",
      status: granted.status,
      already_admin: granted.alreadyAdmin,
      // false means the address already had a login, so no email was sent
      invited,
    },
  };
}

export async function inviteAdmin(
  req: Request,
  deps: Deps,
  log: Log = () => {},
): Promise<Answer> {
  if (req.method === "OPTIONS") return { status: 204, body: {} };
  if (req.method !== "POST") return { status: 405, body: { error: "method_not_allowed" } };

  const jwt = bearerToken(req);
  if (!jwt) return { status: 401, body: { error: "missing_session" } };

  // Who is asking. The auth server verifies the signature; nothing in the body
  // says who the caller is, and nothing in the body is believed about it.
  //
  // A call that fails is not the same as a token that is refused, and it must not
  // be reported as either: 401 would tell the admin their session is bad when the
  // function could not reach the auth server at all. The first deployed run of
  // this function answered a generic 502 here and it took a second look to tell
  // the two apart, which is what this branch is for.
  let caller: string | null;
  try {
    caller = await deps.caller(jwt);
  } catch (e) {
    log(`invite-admin: the auth server call failed: ${(e as Error).message}`);
    return { status: 502, body: { error: "auth_unreachable" } };
  }
  if (!caller) return { status: 401, body: { error: "bad_session" } };

  // The one gate. Not an admin means nothing else happens: no invite, no role.
  if (!(await deps.isAdmin(jwt, caller))) {
    return { status: 403, body: { error: "not_admin" } };
  }

  let body: { email?: unknown; confirm_user_id?: unknown };
  try {
    body = (await req.json()) as { email?: unknown; confirm_user_id?: unknown };
  } catch {
    return { status: 400, body: { error: "bad_body" } };
  }
  // Lowercased once, here: the profile row stores the address lowercased, and a
  // lookup that kept the case would find nothing, invite a login that already
  // exists, and then fail to resolve the one it just heard about.
  const email = typeof body.email === "string" ? body.email.trim().toLowerCase() : "";
  if (!looksLikeEmail(email)) return { status: 400, body: { error: "bad_email" } };
  const confirm = typeof body.confirm_user_id === "string" ? body.confirm_user_id : "";

  // Step 2: the admin has seen the account this address belongs to and said yes.
  if (confirm !== "") {
    const found = await deps.findLogin(email);
    if (!found) return { status: 409, body: { error: "no_login" } };
    if (found.userId !== confirm) {
      // the address and the account no longer agree: someone else's row was
      // created or removed between the two steps
      return { status: 409, body: { error: "changed" } };
    }
    // A login that was never confirmed and never used is not a colleague whose
    // account the admin recognised: it is an address someone registered first,
    // and the name on it is a name they chose.
    const state = await deps.loginState(jwt, found.userId);
    if (state.neverSignedIn) {
      log(`invite-admin: refused a never-used login for ${email} by ${caller}`);
      return { status: 409, body: { error: "never_signed_in" } };
    }
    return grantReply(email, await deps.grant(found.userId, caller), false, log);
  }

  // Step 1: a login that already holds this address is not an invite.
  const existing = await deps.findLogin(email);
  if (existing) {
    const state = await deps.loginState(jwt, existing.userId);
    log(`invite-admin: asked about an existing login for ${email} by ${caller}`);
    return {
      status: 409,
      body: {
        error: "exists",
        user_id: existing.userId,
        name: existing.name,
        already_admin: await deps.isAdminUser(existing.userId),
        created_at: state.createdAt,
        never_signed_in: state.neverSignedIn,
      },
    };
  }

  log(`invite-admin: invite for ${email} by ${caller}`);
  const sent = await deps.invite(email);
  if (sent.state === "rate_limited") {
    // Not "try again": the project sends on Supabase's built-in mailer, which
    // allows a couple of messages an hour, so a retry in a minute fails the same
    // way. The screen says whose limit it is.
    log(`invite-admin: the project's mailer rate-limited the invite for ${email}`);
    return { status: 429, body: { error: "invite_rate_limited" } };
  }
  if (sent.state === "address_not_authorized") {
    // the built-in mailer only delivers to the project's own team addresses
    log(`invite-admin: the project's mailer refused the address ${email}`);
    return { status: 422, body: { error: "invite_address_not_authorized" } };
  }
  if (sent.state === "failed") {
    // the body stays generic; the cause is for whoever reads the function log
    log(`invite-admin: the invite call failed for ${email}: ${sent.cause}`);
    return { status: 502, body: { error: "invite_failed" } };
  }
  if (sent.state === "exists") {
    // a login appeared between the lookup and the invite: same answer as above,
    // resolved again so the screen can still ask about the right account
    const raced = await deps.findLogin(email);
    if (!raced) return { status: 409, body: { error: "no_login" } };
    const state = await deps.loginState(jwt, raced.userId);
    return {
      status: 409,
      body: {
        error: "exists",
        user_id: raced.userId,
        name: raced.name,
        already_admin: await deps.isAdminUser(raced.userId),
        created_at: state.createdAt,
        never_signed_in: state.neverSignedIn,
      },
    };
  }

  // The id GoTrue answered with, never an address: two logins can share one.
  return grantReply(email, await deps.grant(sent.userId, caller), true, log);
}
