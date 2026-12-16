import type { SupabaseClient } from '@supabase/supabase-js';
import {
  buildVendorStores,
  type BranchStoreRow,
  type StoreRow,
  type VendorStore,
} from '../domain/vendor-session.ts';

/**
 * Every store the signed-in person is staff of, oldest membership first, each
 * with its active branches. Read on their own session: vendor_staff shows only
 * their rows, so this list is what they are allowed to act for and nothing else.
 *
 * It used to read one row (`limit 1`, oldest membership) and call that the
 * vendor, which is why a login that covers two stores silently acted for the
 * older one everywhere: no screen chose, and only the gateway noticed.
 */
export async function loadVendorStores(client: SupabaseClient): Promise<VendorStore[]> {
  const { data: auth, error: authError } = await client.auth.getUser();
  if (authError) throw authError;
  const userId = auth.user?.id;
  if (!userId) return [];

  const staff = await client
    .from('vendor_staff')
    .select('vendor_id')
    .eq('user_id', userId)
    .order('created_at', { ascending: true });
  if (staff.error) throw staff.error;
  const vendorIds = [
    ...new Set(
      ((staff.data ?? []) as { vendor_id?: string | null }[])
        .map((row) => row.vendor_id)
        .filter((id): id is string => typeof id === 'string' && id !== ''),
    ),
  ];
  if (vendorIds.length === 0) return [];

  const [vendors, branches] = await Promise.all([
    client.from('vendors').select('id, name').in('id', vendorIds),
    client
      .from('vendor_branches')
      .select('id, vendor_id, name')
      .in('vendor_id', vendorIds)
      .eq('is_active', true)
      .order('created_at', { ascending: true }),
  ]);
  if (vendors.error) throw vendors.error;
  if (branches.error) throw branches.error;

  const found = buildVendorStores((vendors.data ?? []) as StoreRow[], (branches.data ?? []) as BranchStoreRow[]);
  // keep the membership order the query asked for: the vendor rows come back in
  // whatever order the database likes, and "oldest first" is what the screens
  // and the picker read
  return vendorIds
    .map((id) => found.find((store) => store.id === id))
    .filter((store): store is VendorStore => store !== undefined);
}
