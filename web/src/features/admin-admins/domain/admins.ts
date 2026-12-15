// The admins screen's rules, out of the view so they can be tested without a
// browser: what an address has to look like, what each answer means, and how a
// row comes off the wire.
//
// There is one address rule and it is deliberately not a domain rule: admins and
// vendors are staff, not customers, and marketak.com is not ours. This is the
// same check the edge function makes, so the form can say it before a request
// goes out.

export type AdminStatus = 'requested' | 'approved' | 'rejected' | 'revoked';

export interface AdminRow {
  userId: string;
  email: string | null;
  displayName: string | null;
  status: AdminStatus;
  requestedAt: string | null;
  decidedAt: string | null;
  /** Null until the person has signed in once: an approved row with no sign-in is a pending invite. */
  lastSignInAt: string | null;
}

/** Why an invite failed, as far as the screen cares. */
export type AdminFailure =
  | 'notAllowed'
  | 'sessionExpired'
  | 'badEmail'
  | 'inviteFailed'
  | 'noLogin'
  | 'grantFailed'
  | 'changed'
  | 'neverSignedIn'
  /** The project's own mailer refused: its hourly limit, or an address it will not send to. */
  | 'rateLimited'
  | 'addressNotAuthorized'
  | 'failed';

/**
 * What one call to the invite function produced: a role that is now on, or the
 * question the screen has to ask because the address already belongs to someone.
 */
export type InviteOutcome =
  | { kind: 'granted'; email: string; invited: boolean; alreadyAdmin: boolean }
  | {
      kind: 'confirm';
      email: string;
      userId: string;
      name: string | null;
      alreadyAdmin: boolean;
      /** When the login was made, so the dialog can show it beside the name. */
      createdAt: string | null;
      /** True when that login has never been confirmed or used: not a colleague's account. */
      neverSignedIn: boolean;
    };

export class AdminsError extends Error {
  readonly code: AdminFailure;
  constructor(code: AdminFailure) {
    super(`admins:${code}`);
    this.code = code;
  }
}

/**
 * Something before the @, something after it, and a dot in the domain. No domain
 * rule follows it: any address is fine for staff.
 */
export function looksLikeEmail(value: string): boolean {
  return /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(value.trim());
}

/** What the form checks before it calls anything. */
export function validateInvite(email: string): AdminFailure | null {
  return looksLikeEmail(email) ? null : 'badEmail';
}

/**
 * The invite function's own answers, worded. It names the failure in the body, so
 * the screen shows the same sentence whether the check failed here or there.
 *
 * A 401 is its own failure and not "you are not an admin": the session ended, and
 * telling a signed-out admin to ask for permission sends them to the wrong place.
 */
export function inviteFailureFrom(status: number, body: { error?: string }): AdminFailure {
  if (status === 401) return 'sessionExpired';
  if (status === 403) return 'notAllowed';
  if (status === 400) return 'badEmail';
  if (body.error === 'no_login') return 'noLogin';
  if (body.error === 'changed') return 'changed';
  if (body.error === 'never_signed_in') return 'neverSignedIn';
  if (body.error === 'invite_rate_limited') return 'rateLimited';
  if (body.error === 'invite_address_not_authorized') return 'addressNotAuthorized';
  if (body.error === 'invite_failed') return 'inviteFailed';
  if (body.error === 'grant_failed') return 'grantFailed';
  return 'failed';
}

/** The database's answers for the list: the one admin_* functions raise. */
export function adminsFailureFor(error: { code?: string; message?: string }): AdminFailure {
  if (error.code === '42501') return 'notAllowed';
  return 'failed';
}

interface RowWire {
  user_id?: unknown;
  email?: unknown;
  display_name?: unknown;
  status?: unknown;
  requested_at?: unknown;
  decided_at?: unknown;
  last_sign_in_at?: unknown;
}

const STATUSES: AdminStatus[] = ['requested', 'approved', 'rejected', 'revoked'];

/**
 * One row of admin_admins_list(). A status the screen does not know is never
 * read as approved: an unknown state falls back to 'requested', which claims
 * nothing.
 */
export function parseAdminRow(row: RowWire): AdminRow {
  const raw = typeof row.status === 'string' ? row.status : '';
  return {
    userId: typeof row.user_id === 'string' ? row.user_id : '',
    email: typeof row.email === 'string' && row.email.trim() !== '' ? row.email : null,
    displayName:
      typeof row.display_name === 'string' && row.display_name.trim() !== ''
        ? row.display_name
        : null,
    status: (STATUSES as string[]).includes(raw) ? (raw as AdminStatus) : 'requested',
    requestedAt: typeof row.requested_at === 'string' ? row.requested_at : null,
    decidedAt: typeof row.decided_at === 'string' ? row.decided_at : null,
    lastSignInAt: typeof row.last_sign_in_at === 'string' ? row.last_sign_in_at : null,
  };
}

/** An approved row whose login has never signed in: the invite is still pending. */
export function invitePending(row: AdminRow): boolean {
  return row.status === 'approved' && row.lastSignInAt === null;
}
