// Seam for the vendors screen. The Supabase version calls the admin functions
// from migration 0055; every one is admin only.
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
}
