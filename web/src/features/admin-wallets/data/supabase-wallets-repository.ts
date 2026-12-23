import type { SupabaseClient } from '@supabase/supabase-js';
import type { SettingValue } from '../../settings/domain/setting-definitions.ts';
import { failureFor, SettingsError } from '../../settings/domain/settings-repository.ts';
import type { WalletsRepository, WalletsSnapshot } from '../domain/wallets-repository.ts';
import {
  parseCheckoutStatus,
  parseRuleRows,
  parseSettingRows,
  WALLET_KEY_NAMES,
  type CheckoutStatus,
  type WalletRule,
} from '../domain/wallets.ts';

/**
 * Runs on the signed-in admin's own session. Every read is an admin-only call
 * the server already had; the write is update_settings, so the bounds and the
 * change log are the ones the Settings screen uses.
 */
export function createSupabaseWalletsRepository(client: SupabaseClient): WalletsRepository {
  return {
    async load() {
      const [settings, rules, checkout] = await Promise.all([
        client.from('settings').select('key, value').in('key', WALLET_KEY_NAMES),
        client.from('setting_rules').select('key, kind, min_value, max_value, nullable').in('key', WALLET_KEY_NAMES),
        client.rpc('wallet_checkout_status', { p_amount: null }),
      ]);
      // the numbers and their rules are the screen; without them there is
      // nothing to show, so a failure here is the screen's failure
      if (settings.error || rules.error) throw new SettingsError('failed');
      return {
        values: parseSettingRows(settings.data),
        rules: parseRuleRows(rules.data),
        checkout: checkout.error ? null : parseCheckoutStatus(checkout.data),
      };
    },

    async save(changes) {
      const { error } = await client.rpc('update_settings', { p_changes: changes });
      if (error) throw failureFor(error);
    },
  };
}
