import type { SupabaseClient } from '@supabase/supabase-js';
import { buildVendorIdentity, type BranchRow, type VendorIdentity, type VendorRow } from '../domain/vendor-session.ts';

/**
 * The signed-in person's vendor and first active branch, or null when they are
 * not linked to one (an admin, or a login nobody attached to a vendor yet).
 * Every read runs on their own session: vendor_staff shows only their rows.
 */
export async function loadVendorIdentity(client: SupabaseClient): Promise<VendorIdentity | null> {
  const { data: auth, error: authError } = await client.auth.getUser();
  if (authError) throw authError;
  const userId = auth.user?.id;
  if (!userId) return null;

  const staff = await client
    .from('vendor_staff')
    .select('vendor_id')
    .eq('user_id', userId)
    .order('created_at', { ascending: true })
    .limit(1);
  if (staff.error) throw staff.error;
  const vendorId = (staff.data?.[0] as { vendor_id: string } | undefined)?.vendor_id;
  if (!vendorId) return null;

  const [vendor, branch] = await Promise.all([
    client.from('vendors').select('id, name').eq('id', vendorId).maybeSingle(),
    client
      .from('vendor_branches')
      .select('id, name')
      .eq('vendor_id', vendorId)
      .eq('is_active', true)
      .order('created_at', { ascending: true })
      .limit(1),
  ]);
  if (vendor.error) throw vendor.error;
  if (branch.error) throw branch.error;
  const branchRow = branch.data?.[0] as BranchRow | undefined;
  if (!vendor.data || !branchRow) return null;
  return buildVendorIdentity(vendor.data as VendorRow, branchRow);
}
