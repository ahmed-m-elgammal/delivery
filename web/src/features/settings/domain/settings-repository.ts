// Seam for the settings screen. The Supabase version reads the settings table
// and writes only through update_settings (migration 0049); the demo version
// keeps the seeded defaults in memory.
import type { SettingValue } from './setting-definitions';

export interface SettingHistoryEntry {
  id: number;
  key: string;
  oldValue: SettingValue;
  newValue: SettingValue;
  /** Display name of the admin who saved it; null when the account is gone. */
  changedBy: string | null;
  /** ISO timestamp. */
  at: string;
}

export type SettingsFailure =
  | 'forbidden'
  | 'invalid_value'
  | 'unknown_setting'
  | 'nothing_to_save'
  | 'failed';

export class SettingsError extends Error {
  readonly code: SettingsFailure;
  readonly key: string | null;
  constructor(code: SettingsFailure, key: string | null = null) {
    super(code);
    this.code = code;
    this.key = key;
  }
}

/** Maps a Supabase error to a typed failure. The server message is 'update_settings:<code>:<key>'. */
export function failureFor(error: { code?: string; message?: string }): SettingsError {
  if (error.code === '42501') return new SettingsError('forbidden');
  const [scope, code, key] = (error.message ?? '').split(':');
  if (scope === 'update_settings') {
    if (code === 'invalid_value' || code === 'unknown_setting' || code === 'nothing_to_save') {
      return new SettingsError(code, key || null);
    }
  }
  return new SettingsError('failed');
}

export interface SettingsRepository {
  /** Every saved setting, key to value. */
  load(): Promise<Record<string, SettingValue>>;
  /** Saves the pairs together: all or none. */
  save(changes: Record<string, SettingValue>): Promise<void>;
  /** Newest first. */
  history(): Promise<SettingHistoryEntry[]>;
}
