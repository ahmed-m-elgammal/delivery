// Seam for the vendors screen. The Supabase version calls the admin functions
// from migration 0055; every one is admin only.
import type { AdminVendor, NewVendor, VendorStatus } from './vendors';

export interface AdminVendorsRepository {
  list(): Promise<AdminVendor[]>;
  create(vendor: NewVendor): Promise<string>;
  setStatus(vendorId: string, status: VendorStatus): Promise<void>;
  /** Link a login, found by its phone, as the vendor's owner. */
  assignOwner(vendorId: string, phone: string): Promise<void>;
}
