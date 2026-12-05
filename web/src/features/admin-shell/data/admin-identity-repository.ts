import type { SupabaseClient } from '@supabase/supabase-js';
import { identityFromName, type AdminIdentity } from '../domain/admin-identity.ts';

/** The signed-in admin's own users row, read on their own session. Null when unreadable. */
export async function readAdminIdentity(client: SupabaseClient): Promise<AdminIdentity | null> {
  try {
    const { data: session } = await client.auth.getSession();
    const uid = session.session?.user.id;
    if (!uid) return null;
    const { data, error } = await client.from('users').select('display_name').eq('id', uid).maybeSingle();
    if (error || !data) return null;
    return identityFromName((data as { display_name?: string | null }).display_name ?? null, uid);
  } catch {
    return null;
  }
}
