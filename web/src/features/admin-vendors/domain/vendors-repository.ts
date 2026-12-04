// Seam for the vendors list. The Supabase version is one select on vendors
// with the branch count and today's order count, columns the row draws only.
import type { AdminVendor } from './vendors';

export interface AdminVendorsRepository {
  list(): Promise<AdminVendor[]>;
}
