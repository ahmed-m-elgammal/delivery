// reset-vendor-password: an admin sets a new password on a shop's owner login,
// from the shop's Manage sheet in the admin dashboard.
//
// Why it is a function and not a button: changing a password on another account
// needs the project's service_role key, and a browser must never hold one. The
// dashboard sends the signed-in admin's own session here, this function asks the
// auth server who that is, asks user_roles whether they are an approved admin -
// the same question is_admin() answers - and only then changes anything.
//
// Three things this function is built around:
//   * Only the password. The shop, its name, its type, its delivery mode, its
//     menu, its branches and its orders are not touched here, and the only
//     database write is the audit row the trail needs.
//   * No mail, ever. These logins live on marketak.internal, a reserved domain
//     nobody can receive mail on, so nothing is sent and nothing is asked of the
//     project's mailer. The admin reads the new password off the screen.
//   * A shop with no owner login is answered plainly (`no_owner_login`), never
//     with a failure the admin has to decode. That is the shop to give a login
//     first, with create-vendor-login.
//
// The logic lives here with its calls injected, so the whole order can be tested
// without a network (reset_test.ts). supabase.ts is the real thing, and rules.ts
// holds the password and header rules it applies.

import { bearerToken, passwordProblem } from "./rules.ts";

/** The role check's three answers: yes, no, and "the question could not be asked". */
export type AdminAnswer = true | false | "error";

/** Who runs the shop, read on the service key before anything is changed. */
export type OwnerAnswer =
  | { state: "owner"; userId: string; email: string | null }
  /** The shop has no owner login: the answer the screen words plainly. */
  | { state: "none" }
  /** The shop itself is gone. Its own answer, so it is not read as "no login". */
  | { state: "no_vendor" }
  /** The read failed. Nothing is changed: a reset must not slip past a failed check. */
  | { state: "error" };

export type SetAnswer =
  | { ok: true }
  /** `code` is "gone" when the auth server has no such login any more. */
  | { ok: false; code: "gone" | "failed"; cause?: string };

export type RecordAnswer =
  | { ok: true }
  /** `cause` goes to the function log, never to the browser. */
  | { ok: false; code: "not_admin" | "no_owner" | "no_vendor" | "failed"; cause?: string };

/** What this function needs from the outside world, one call per step. */
export interface Deps {
  /** The uid the auth server itself confirms for this token, or null. */
  caller(jwt: string): Promise<string | null>;
  /**
   * Whether user_roles says this uid holds an approved admin role. `error` is the
   * read itself failing, which must not be answered as "not an admin".
   */
  isAdmin(jwt: string, uid: string): Promise<AdminAnswer>;
  /** The shop's owner login, read on the service key. */
  ownerOf(vendorId: string): Promise<OwnerAnswer>;
  /** Sets a new password on that login, on the service key. No mail is sent. */
  setPassword(userId: string, password: string): Promise<SetAnswer>;
  /** admin_record_vendor_password_reset (0239) in the database, on the caller's token. */
  recordReset(jwt: string, vendorId: string, userId: string): Promise<RecordAnswer>;
}

/** Every call leaves a line naming the caller and the shop. Never the password. */
export type Log = (line: string) => void;

export interface Answer {
  status: number;
  body: Record<string, unknown>;
}

/**
 * The record call's refusal, as the reply the screen words.
 *
 * Every one of them is the same sentence, and that is the point: the password is
 * already the new one by the time this runs, so "you are not an admin" or "this
 * shop has no owner" would be read as "nothing happened" and acted on by trying
 * again in the wrong place. What the admin is told is what is true - the password
 * changed and the trail did not take it - and the reason goes to the log, where
 * whoever reads the trail afterwards can find it.
 */
function recordRefusal(
  recorded: Extract<RecordAnswer, { ok: false }>,
  log: Log,
): Answer {
  log(
    `reset-vendor-password: the password was set and the row was not: ${recorded.code}` +
      (recorded.cause ? ` (${recorded.cause})` : ""),
  );
  return { status: 502, body: { error: "audit_failed" } };
}

export async function resetVendorPassword(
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
    log(`reset-vendor-password: the auth server call failed: ${(e as Error).message}`);
    return { status: 502, body: { error: "auth_unreachable" } };
  }
  if (!caller) return { status: 401, body: { error: "bad_session" } };

  // The one gate. Not an admin means nothing else happens: no password is
  // changed and no row is written.
  const admin = await deps.isAdmin(jwt, caller);
  if (admin === "error") {
    log(`reset-vendor-password: the role check could not be read for ${caller}`);
    return { status: 502, body: { error: "role_check_failed" } };
  }
  if (!admin) return { status: 403, body: { error: "not_admin" } };

  let body: { vendor_id?: unknown; password?: unknown };
  try {
    body = (await req.json()) as typeof body;
  } catch {
    return { status: 400, body: { error: "bad_body" } };
  }
  const vendorId = typeof body.vendor_id === "string" ? body.vendor_id.trim() : "";
  if (vendorId === "") return { status: 400, body: { error: "bad_vendor" } };
  // No password is a read, not a change: the sheet names the login before the
  // admin presses the button, so he knows whose password he is about to set and
  // whom to hand it to. It still goes through the owner checks below, so a shop
  // with no login answers the same sentence on both paths.
  const password = typeof body.password === "string" ? body.password : "";
  const readOnly = password === "";
  if (!readOnly && passwordProblem(password)) {
    return { status: 400, body: { error: "bad_password" } };
  }

  const owner = await deps.ownerOf(vendorId);
  if (owner.state === "error") return { status: 502, body: { error: "owner_check_failed" } };
  if (owner.state === "no_vendor") return { status: 404, body: { error: "vendor_not_found" } };
  if (owner.state === "none") {
    log(`reset-vendor-password: ${vendorId} has no owner login, asked by ${caller}`);
    return { status: 409, body: { error: "no_owner_login" } };
  }

  if (readOnly) {
    return { status: 200, body: { status: "owner", email: owner.email } };
  }

  const set = await deps.setPassword(owner.userId, password);
  if (!set.ok) {
    if (set.code === "gone") {
      log(`reset-vendor-password: the owner login of ${vendorId} is gone, asked by ${caller}`);
      return { status: 409, body: { error: "login_gone" } };
    }
    log(`reset-vendor-password: the password call failed for ${vendorId}: ${set.cause ?? ""}`);
    return { status: 502, body: { error: "reset_failed" } };
  }

  // The password is the new one from here on. The row comes second because the
  // trail is append-only: a row written first would claim a change that may
  // never have happened.
  const recorded = await deps.recordReset(jwt, vendorId, owner.userId);
  if (!recorded.ok) {
    log(`reset-vendor-password: the password was set on ${vendorId} and not recorded`);
    return recordRefusal(recorded, log);
  }

  log(`reset-vendor-password: reset the owner login of ${vendorId}, asked by ${caller}`);
  return { status: 200, body: { status: "reset", email: owner.email } };
}
