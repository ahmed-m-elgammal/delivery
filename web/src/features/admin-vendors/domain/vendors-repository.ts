// Seam for the vendors screen. The Supabase version calls the admin functions
// from migration 0055; every one is admin only.
import type { GeoPoint } from '../../map/domain/geo.ts';
import type { AdminBranch } from './branch-location.ts';
import type { AdminVendor, NewVendor, VendorStatus } from './vendors';

export interface AdminVendorsRepository {
  list(): Promise<AdminVendor[]>;
  create(vendor: NewVendor): Promise<string>;
  setStatus(vendorId: string, status: VendorStatus): Promise<void>;
  /**
   * Link a login, found by its email, as the vendor's owner. The address is the
   * one the login was created with: a login made in the Auth dashboard has no
   * phone, and no dashboard screen sets one (migration 0077).
   */
  assignOwner(vendorId: string, email: string): Promise<void>;
  /**
   * One row per branch, with its point read out for the map (0235). The point
   * is what the customer home map pins the shop with.
   */
  branches(vendorId: string): Promise<AdminBranch[]>;
  /** Writes one branch's point, admin only. A null point clears it (0235). */
  setBranchLocation(branchId: string, point: GeoPoint | null): Promise<void>;
}
