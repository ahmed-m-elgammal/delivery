// delete-account: removes the login behind a customer's account, after the
// database has anonymized the profile.
//
// Apple's 5.1.1(v) reads a login that survives a "delete my account" as
// deactivation, not deletion, so this is the step that makes the deletion real.
//
// The order matters. The profile is anonymized first, through
// delete_my_account() with the caller's own token, so every refusal the app
// already knows still applies (an order on the way, a rider's cash, a rider's
// part in flight) and there is still exactly one writer of personal data. The
// login is deleted second, with the service role. If that second step fails the
// answer is a 502 the phone can retry: the profile is already anonymous,
// delete_my_account() is repeatable (0174), and the retry finishes the job
// instead of refusing with 'profile_missing'.
//
// A phone whose answer was lost sends the same request again. Its token no
// longer belongs to a user, so the auth server will not confirm it; the
// function then asks whether that login still exists and answers "deleted"
// when it does not. Nothing destructive ever runs on an unverified token.

import { tokenSubject } from "./token.ts";

export interface Deps {
  /** The uid this token belongs to, verified by the auth server; null if it will not confirm it. */
  caller(jwt: string): Promise<string | null>;
  /** Whether a login row still exists for this uid, for the retry above. */
  loginExists(uid: string): Promise<boolean>;
  /** Runs delete_my_account() as the caller. null when it succeeded, else the refusal code. */
  anonymize(jwt: string): Promise<string | null>;
  /** Deletes the login row. false when the admin call failed. */
  deleteLogin(uid: string): Promise<boolean>;
}

export interface Answer {
  status: number;
  body: Record<string, unknown>;
}

function refuse(status: number, error: string, extra: Record<string, unknown> = {}): Answer {
  return { status, body: { error, ...extra } };
}

export function bearerToken(req: Request): string | null {
  const header = req.headers.get("Authorization") ?? "";
  const match = header.match(/^Bearer\s+(.+)$/i);
  const token = match?.[1]?.trim();
  return token ? token : null;
}

export async function deleteAccount(req: Request, deps: Deps): Promise<Answer> {
  if (req.method !== "POST") return refuse(405, "method_not_allowed");

  const jwt = bearerToken(req);
  if (!jwt) return refuse(401, "not_signed_in");

  const uid = await deps.caller(jwt);
  if (!uid) {
    // The auth server will not confirm this token. If the login it names is
    // already gone, this is the phone retrying and the account is deleted.
    const subject = tokenSubject(jwt);
    if (subject && !(await deps.loginExists(subject))) {
      return { status: 200, body: { deleted: true, already: true } };
    }
    return refuse(401, "not_signed_in");
  }

  const refusal = await deps.anonymize(jwt);
  // 'profile_missing' is the one refusal that is not a reason to keep the
  // login: the database has no profile row for this verified account, so there
  // is nothing to anonymize and nothing the business keeps. A login that
  // outlives the delete is exactly what Apple refuses, so the login is deleted
  // anyway. Every other refusal is passed back untouched.
  if (refusal && refusal !== "profile_missing") return refuse(409, refusal);

  if (!(await deps.deleteLogin(uid))) return refuse(502, "login_not_deleted", { retryable: true });
  return { status: 200, body: { deleted: true } };
}
