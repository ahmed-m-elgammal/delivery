import type { SupabaseClient } from '@supabase/supabase-js';
import type { SettingValue } from '../domain/setting-definitions';
import {
  failureFor,
  SettingsError,
  type SettingHistoryEntry,
  type SettingsRepository,
} from '../domain/settings-repository';

interface SettingRow {
  key: string;
  value: SettingValue;
}

interface HistoryRow {
  id: number;
  key: string;
  old_value: SettingValue;
  new_value: SettingValue;
  changed_by_name: string | null;
  at: string;
}

const HISTORY_PAGE = 30;

/**
 * Runs on the signed-in admin's own session. Reading settings is allowed by the
 * settings policy; every write goes through update_settings, which refuses
 * anyone who is not an admin and checks each value against setting_rules.
 */
export function createSupabaseSettingsRepository(client: SupabaseClient): SettingsRepository {
  return {
    async load() {
      const { data, error } = await client.from('settings').select('key, value');
      if (error) throw new SettingsError('failed');
      const values: Record<string, SettingValue> = {};
      for (const row of (data ?? []) as SettingRow[]) values[row.key] = row.value ?? null;
      return values;
    },
    async save(changes) {
      const { error } = await client.rpc('update_settings', { p_changes: changes });
      if (error) throw failureFor(error);
    },
    async history() {
      const { data, error } = await client.rpc('list_settings_history', { p_limit: HISTORY_PAGE });
      if (error) throw failureFor(error);
      return ((data ?? []) as HistoryRow[]).map((row): SettingHistoryEntry => ({
        id: row.id,
        key: row.key,
        oldValue: row.old_value ?? null,
        newValue: row.new_value ?? null,
        changedBy: row.changed_by_name,
        at: row.at,
      }));
    },
  };
}
