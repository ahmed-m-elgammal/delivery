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
}

/** Why an invite failed, as far as the screen cares. */
export type AdminFailure =
  | 'notAllowed'
  | 'badEmail'
  | 'inviteFailed'
  | 'noLogin'
  | 'grantFailed'
  | 'failed';

export class AdminsError extends Error {
  readonly code: AdminFailure;
  constructor(code: AdminFailure) {
    super(`admins:${code}`);
    this.code = code;
  }
}

/** An @ with something on both sides. No domain rule follows it. */
export function looksLikeEmail(value: string): boolean {
  return /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(value.trim());
}

/** What the form checks before it calls anything. */
export function validateInvite(email: string): AdminFailure | null {
  return looksLikeEmail(email) ? null : 'badEmail';
}

/**
 * The edge function's own answers, worded. It names the failure in the body, so
 * the screen shows the same sentence whether the check failed here or there.
 */
export function inviteFailureFrom(status: number, body: { error?: string }): AdminFailure {
  if (status === 403) return 'notAllowed';
  if (status === 401) return 'notAllowed';
  if (status === 400) return 'badEmail';
  if (body.error === 'no_login') return 'noLogin';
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
}

/** One row of admin_admins_list(). A missing name stays null; the screen shows the address. */
export function parseAdminRow(row: RowWire): AdminRow {
  const status = typeof row.status === 'string' ? row.status : 'approved';
  return {
    userId: typeof row.user_id === 'string' ? row.user_id : '',
    email: typeof row.email === 'string' && row.email.trim() !== '' ? row.email : null,
    displayName:
      typeof row.display_name === 'string' && row.display_name.trim() !== ''
        ? row.display_name
        : null,
    status: (['requested', 'approved', 'rejected', 'revoked'].includes(status)
      ? status
      : 'approved') as AdminStatus,
    requestedAt: typeof row.requested_at === 'string' ? row.requested_at : null,
    decidedAt: typeof row.decided_at === 'string' ? row.decided_at : null,
  };
}
