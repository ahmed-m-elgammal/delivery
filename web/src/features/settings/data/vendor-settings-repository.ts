import type { SupabaseClient } from '@supabase/supabase-js';
import { isDemoBackend, supabaseClient } from '@/lib/supabase';
import {
  parseVendorSettings,
  VENDOR_SETTING_KEYS,
  vendorSettings,
  type VendorSettings,
  type VendorSettingsRow,
} from '../domain/vendor-settings';

/**
 * The business settings the vendor screens read (rule 5: fees, timers and
 * limits come from the settings table, never from a constant). One small read
 * of three keys on the signed-in person's own session; the settings_read
 * policy allows any signed-in user to read them.
 *
 * A settings read that fails does not break a board: the documented defaults
 * are the values the table is seeded with.
 */
export async function loadVendorSettings(client: SupabaseClient | null): Promise<VendorSettings> {
  if (!client) return vendorSettings;
  try {
    const { data, error } = await client
      .from('settings')
      .select('key, value')
      .in('key', VENDOR_SETTING_KEYS);
    if (error) return vendorSettings;
    return parseVendorSettings((data ?? []) as VendorSettingsRow[]);
  } catch {
    return vendorSettings;
  }
}

/** Composition root: the real client when the build has one, defaults otherwise. */
export const vendorSettingsRepository = {
  load: () => loadVendorSettings(isDemoBackend ? null : supabaseClient),
};
