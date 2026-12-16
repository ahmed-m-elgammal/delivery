// Access codes that grant the rider role (0204). One code carries a number of
// uses and an expiry, and every redemption is kept: that is what lets a single
// code onboard a launch batch of riders without becoming a permanent door.
export interface RoleCodeRedemption {
  name: string;
  email: string;
  redeemedAt: string;
}

export interface RoleCode {
  id: string;
  code: string;
  maxUses: number;
  usedCount: number;
  expiresAt: string;
  revokedAt: string | null;
  note: string | null;
  createdAt: string;
  createdBy: string;
  redemptions: RoleCodeRedemption[];
}

/** The row `admin_list_role_codes()` answers with. */
export interface RoleCodeRow {
  id: string;
  code: string;
  role: string;
  max_uses: number;
  used_count: number;
  expires_at: string;
  revoked_at: string | null;
  note: string | null;
  created_at: string;
  created_by: string | null;
  redemptions: { name: string | null; email: string | null; redeemed_at: string }[] | null;
}

/** Why a code can no longer be redeemed, or null while it can. */
export type RoleCodeState = 'used' | 'expired' | 'revoked';

/** The server's own bound (0204). How many riders a code serves is the admin's
 * number to type: nothing here guesses a batch size. */
export const MAX_CODE_USES = 100;
export const DEFAULT_CODE_DAYS = 7;

const str = (value: unknown): string => (typeof value === 'string' ? value : '');
const num = (value: unknown): number =>
  typeof value === 'number' && Number.isFinite(value) ? value : 0;

export function parseRoleCode(row: RoleCodeRow): RoleCode {
  return {
    id: row.id,
    code: str(row.code),
    maxUses: num(row.max_uses),
    usedCount: num(row.used_count),
    expiresAt: str(row.expires_at),
    revokedAt: row.revoked_at ? str(row.revoked_at) : null,
    note: row.note ? str(row.note) : null,
    createdAt: str(row.created_at),
    createdBy: str(row.created_by),
    redemptions: (row.redemptions ?? []).map((entry) => ({
      name: str(entry.name),
      email: str(entry.email),
      redeemedAt: str(entry.redeemed_at),
    })),
  };
}

export function usesLeft(code: RoleCode): number {
  return Math.max(0, code.maxUses - code.usedCount);
}

/**
 * Why a code cannot be redeemed any more, or null while it can. Revoked wins
 * over the other two: it is the one an admin did on purpose, and it is the one
 * that says so to whoever reads the list.
 */
export function codeState(code: RoleCode, now: Date): RoleCodeState | null {
  if (code.revokedAt) return 'revoked';
  if (usesLeft(code) === 0) return 'used';
  const expires = Date.parse(code.expiresAt);
  if (Number.isFinite(expires) && expires <= now.getTime()) return 'expired';
  return null;
}

/** The field the create form has wrong, or null when both are fine. */
export function createCodeProblem(uses: string, days: string): 'uses' | 'days' | null {
  const parsedUses = Number(uses.trim());
  if (!Number.isInteger(parsedUses) || parsedUses < 1 || parsedUses > MAX_CODE_USES) return 'uses';
  const parsedDays = Number(days.trim());
  if (!Number.isFinite(parsedDays) || parsedDays <= 0 || parsedDays > 365) return 'days';
  return null;
}

/** The day an expiry falls on, as the shared date formatter wants it. */
export function expiryDay(code: RoleCode): string {
  return code.expiresAt.slice(0, 10);
}

/** When a code made now with [days] to live would expire, as the RPC wants it. */
export function expiryFromDays(days: number, now: Date): string {
  return new Date(now.getTime() + days * 24 * 60 * 60 * 1000).toISOString();
}
