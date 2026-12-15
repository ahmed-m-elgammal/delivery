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
// The logic lives here with its calls injected, so the whole order can be tested
// without a network (invite_test.ts). supabase.ts is the real thing.

/** What this function needs from the outside world, one call per step. */
export interface Deps {
  /** The uid the auth server itself confirms for this token, or null. */
  caller(jwt: string): Promise<string | null>;
  /** Whether user_roles says this uid holds an approved admin role. */
  isAdmin(jwt: string, uid: string): Promise<boolean>;
  /**
   * Sends the GoTrue invite. `exists` means the address already has a login,
   * which is not a failure: the role is granted either way.
   */
  invite(email: string): Promise<"invited" | "exists" | "failed">;
  /** grant_admin() in the database, on the service key. */
  grant(email: string, decidedBy: string): Promise<GrantAnswer>;
}

export type GrantAnswer =
  | { ok: true; userId: string; status: string }
  | { ok: false; code: "no_login" | "failed" };

export interface Answer {
  status: number;
  body: Record<string, unknown>;
}

/** The address rule this feature has: an @ with something on both sides. No domain rule. */
export function looksLikeEmail(value: string): boolean {
  const email = value.trim();
  return /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email);
}

/** The token in an Authorization header, or null when there is none. */
export function bearerToken(req: Request): string | null {
  const header = req.headers.get("Authorization") ?? "";
  const match = /^Bearer\s+(.+)$/i.exec(header.trim());
  return match ? match[1].trim() : null;
}

export async function inviteAdmin(req: Request, deps: Deps): Promise<Answer> {
  if (req.method !== "POST") return { status: 405, body: { error: "method_not_allowed" } };

  const jwt = bearerToken(req);
  if (!jwt) return { status: 401, body: { error: "missing_session" } };

  // Who is asking. The auth server verifies the signature; nothing in the body
  // says who the caller is, and nothing in the body is believed about it.
  const caller = await deps.caller(jwt);
  if (!caller) return { status: 401, body: { error: "bad_session" } };

  // The one gate. Not an admin means nothing else happens: no invite, no role.
  if (!(await deps.isAdmin(jwt, caller))) {
    return { status: 403, body: { error: "not_admin" } };
  }

  let body: { email?: unknown };
  try {
    body = (await req.json()) as { email?: unknown };
  } catch {
    return { status: 400, body: { error: "bad_body" } };
  }
  const email = typeof body.email === "string" ? body.email.trim() : "";
  if (!looksLikeEmail(email)) return { status: 400, body: { error: "bad_email" } };

  const sent = await deps.invite(email);
  if (sent === "failed") return { status: 502, body: { error: "invite_failed" } };

  const granted = await deps.grant(email, caller);
  if (!granted.ok) {
    // The invite is already out; saying so keeps the screen honest instead of
    // claiming nothing happened.
    return {
      status: granted.code === "no_login" ? 409 : 502,
      body: {
        error: granted.code === "no_login" ? "no_login" : "grant_failed",
        invited: sent === "invited",
      },
    };
  }

  return {
    status: 200,
    body: {
      email,
      user_id: granted.userId,
      role: "admin",
      status: granted.status,
      // false means the address already had a login, so no email was sent
      invited: sent === "invited",
    },
  };
}
