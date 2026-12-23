// Seam for the vendors screen. The Supabase version calls the admin functions
// from migration 0055; every one is admin only.
import type { GeoPoint } from '../../map/domain/geo.ts';
import type { AdminBranch } from './branch-location.ts';
import type { AdminVendor, NewVendor, VendorEdit, VendorStatus } from './vendors';
import type { RemovalOutcome } from './vendor-removal';
import type { VendorLogin } from './vendor-login';

export interface AdminVendorsRepository {
  list(): Promise<AdminVendor[]>;
  create(vendor: NewVendor): Promise<string>;
  setStatus(vendorId: string, status: VendorStatus): Promise<void>;
  /**
   * The edit screen: the two names, the type and the delivery mode, and nothing
   * else. The slug stays as it is, and the login, the menu and the orders are
   * not touched (0238).
   */
  edit(vendorId: string, edit: VendorEdit): Promise<void>;
  /**
   * Removes a shop that has no order, with its branches, its menu and its owner
   * link. Refuses - it does not cascade - when the shop has an order, a promo
   * code or a linked rider. The remove-vendor function removes the login the
   * shop was run on when that login runs nothing else.
   */
  remove(vendorId: string): Promise<RemovalOutcome>;
  /**
   * Link a login, found by its email, as the vendor's owner. The address is the
   * one the login was created with: a login made in the Auth dashboard has no
   * phone, and no dashboard screen sets one (migration 0077).
   */
  assignOwner(vendorId: string, email: string): Promise<void>;
  /**
   * The shop's login, made and linked in one call: the create-vendor-login edge
   * function, because creating a login needs a key a browser must not hold.
   * `existingEmail` links a login that is already there instead of making one.
   */
  createOwnerLogin(
    vendorId: string,
    login: { password: string; existingEmail?: string },
  ): Promise<VendorLogin>;
  /**
   * One row per branch, with its point read out for the map (0235). The point
   * is what the customer home map pins the shop with.
   */
  branches(vendorId: string): Promise<AdminBranch[]>;
  /** Writes one branch's point, admin only. A null point clears it (0235). */
  setBranchLocation(branchId: string, point: GeoPoint | null): Promise<void>;
}
