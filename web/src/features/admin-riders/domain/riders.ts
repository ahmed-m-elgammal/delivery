// Admin riders list: who has asked for or holds driver mode, which vendor
// they are linked to and the cash they still owe Marketak (integer piasters).
export type RiderStatus = 'requested' | 'approved' | 'rejected' | 'revoked';
export type RiderDecision = 'approve' | 'reject' | 'revoke' | 'restore';
export type RiderFilter = 'all' | RiderStatus;
export const RIDER_FILTERS: RiderFilter[] = ['all', 'requested', 'approved', 'rejected', 'revoked'];

export interface AdminRider {
  userId: string;
  name: string;
  email: string;
  phone: string;
  status: RiderStatus;
  /** `user_roles.requested_at`: when this row's request was sent, for display. */
  requestedAt?: string;
  /** `user_roles.request_generation`: the identity of this application, sent
   * back with every decision so the server refuses a click that belongs to a
   * row the applicant has since cancelled, asked again, or had decided
   * elsewhere. Empty only when the server sent none, and then no decision may
   * be sent at all. */
  requestGeneration?: string;
  vendorId: string | null;
  vendorNameAr: string;
  vendorNameEn: string;
  isOnline: boolean;
  owesPiasters: number;
}

export interface RiderVendorOption {
  id: string;
  nameAr: string;
  nameEn: string;
}

export interface RiderRow {
  user_id: string;
  name: string | null;
  email: string | null;
  phone: string | null;
  status: string;
  requested_at?: string | null;
  request_generation?: string | null;
  vendor_id: string | null;
  vendor_name: { ar?: unknown; en?: unknown } | null;
  is_online: boolean | null;
  owes: number | string | null;
}

const STATUSES: RiderStatus[] = ['requested', 'approved', 'rejected', 'revoked'];
const str = (value: unknown): string => (typeof value === 'string' ? value.trim() : '');

export function parseRider(row: RiderRow): AdminRider {
  const status = STATUSES.find((candidate) => candidate === row.status) ?? 'requested';
  const owes = Number(row.owes ?? 0);
  return {
    userId: row.user_id,
    name: str(row.name),
    email: str(row.email),
    phone: str(row.phone),
    status,
    requestedAt: str(row.requested_at),
    requestGeneration: str(row.request_generation),
    vendorId: row.vendor_id,
    vendorNameAr: str(row.vendor_name?.ar) || str(row.vendor_name?.en),
    vendorNameEn: str(row.vendor_name?.en) || str(row.vendor_name?.ar),
    isOnline: row.is_online === true,
    owesPiasters: Number.isFinite(owes) ? Math.round(owes) : 0,
  };
}

export function filterRiders(riders: AdminRider[], filter: RiderFilter, query: string): AdminRider[] {
  const needle = query.trim().toLowerCase();
  return riders.filter((rider) => {
    if (filter !== 'all' && rider.status !== filter) return false;
    if (!needle) return true;
    return [rider.name, rider.email, rider.phone].some((value) => value.toLowerCase().includes(needle));
  });
}

export function countRiders(riders: AdminRider[]): Record<RiderFilter, number> {
  const counts: Record<RiderFilter, number> = { all: riders.length, requested: 0, approved: 0, rejected: 0, revoked: 0 };
  for (const rider of riders) counts[rider.status] += 1;
  return counts;
}

/** The decisions that make sense for a status, in button order. A decided row
 * is restored, never approved again: approve is a decision on a pending
 * request, and the server refuses it on anything else. */
export function decisionsFor(status: RiderStatus): RiderDecision[] {
  if (status === 'requested') return ['approve', 'reject'];
  if (status === 'approved') return ['revoke'];
  return ['restore'];
}
