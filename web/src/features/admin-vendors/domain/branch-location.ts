// A branch's point on the map: what the admin screen reads, checks and writes.
//
// The read is admin_vendor_branches and the write admin_set_branch_location,
// both added in 0235 and both admin only. They answer jsonb, and the point
// arrives as two numbers because geography is not one: lat is st_y and lon is
// st_x, the order every map in this app draws in.
//
// Nothing here decides where a shop is. A point that is a valid pair but in the
// wrong place is a judgement about the shop, and the admin making the pick is
// the one who can make it; the guards here only refuse what is not a point at
// all, which is the same line the database function draws.
import { isUsablePin, type GeoPoint } from '../../map/domain/geo.ts';

export interface AdminBranch {
  id: string;
  name: string;
  address: string;
  /** Null when nobody has set the branch's point yet: a real state, not zero. */
  point: GeoPoint | null;
  isActive: boolean;
}

export type BranchLocationFailure = 'notAllowed' | 'notFound' | 'invalidPoint' | 'failed';

export class BranchLocationError extends Error {
  readonly code: BranchLocationFailure;
  constructor(code: BranchLocationFailure) {
    super(`branchLocation:${code}`);
    this.code = code;
  }
}

/** One row of admin_vendor_branches, as the database answers it. */
export interface BranchRow {
  id: string;
  name: string | null;
  address: string | null;
  lat: number | null;
  lon: number | null;
  is_active: boolean;
}

/** A point is kept only when both halves make one; half a pair is no point. */
export function parseBranchRow(row: BranchRow): AdminBranch {
  const point =
    row.lat === null || row.lon === null
      ? null
      : { lat: Number(row.lat), lon: Number(row.lon) };
  return {
    id: row.id,
    name: row.name ?? '',
    address: row.address ?? '',
    point: point && isUsablePin(point) ? point : null,
    isActive: row.is_active,
  };
}

/** What the screen checks before it saves. Null clearing is a real save, not a gap. */
export function validateBranchPoint(point: GeoPoint | null): BranchLocationFailure | null {
  if (point === null) return null;
  return isUsablePin(point) ? null : 'invalidPoint';
}

/** A drag saves what the pin shows: five decimals is about a metre. */
export function roundPoint(point: GeoPoint): GeoPoint {
  const places = 100000;
  return { lat: Math.round(point.lat * places) / places, lon: Math.round(point.lon * places) / places };
}

/** Map a database error to the failure the screen words. */
export function branchLocationFailureFor(error: { code?: string; message?: string }): BranchLocationFailure {
  if (error.code === '42501') return 'notAllowed';
  const message = error.message ?? '';
  if (message.includes('branch_location:invalid_point')) return 'invalidPoint';
  if (message.includes('branch_location:branch_not_found')) return 'notFound';
  return 'failed';
}
