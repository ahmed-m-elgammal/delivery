// The settings rows, read and written the way the app does it.
//
// A signed-out reader sees only public_settings_keys(), so the fee and
// commission rows need an admin token: the fee legs pass one in.
import { table, rpc, errorText } from './api';

/** A settings row, as the app reads it: the value is already JSON. */
export async function settingValue(key: string): Promise<unknown> {
  const result = await table('settings', `select=key,value&key=eq.${key}`);
  const row = Array.isArray(result.data) ? result.data[0] : null;
  if (!row) throw new Error(`no settings row for ${key}: ${result.status} ${errorText(result)}`);
  return row.value;
}

/**
 * The server's own door for a settings value, the one the admin screen uses.
 * The suite only calls it to put a value back the way it found it, so a run
 * that dies halfway does not leave the project changed.
 */
export async function setSetting(key: string, value: unknown, adminToken: string): Promise<void> {
  const result = await rpc('update_settings', { p_changes: { [key]: value } }, adminToken);
  if (result.status >= 300) throw new Error(`update_settings ${key} failed: ${result.status} ${errorText(result)}`);
}

/**
 * Every settings row the money legs need, as plain values. Read with an admin
 * token: RLS shows a signed-out reader only public_settings_keys(), and the fee
 * and commission rows are not public.
 */
export async function settingsValues(keys: string[], adminToken: string): Promise<Record<string, unknown>> {
  const result = await table('settings', 'select=key,value', adminToken);
  if (result.status !== 200) throw new Error(`settings unreadable: ${result.status} ${errorText(result)}`);
  const rows = (Array.isArray(result.data) ? result.data : []) as { key: string; value: unknown }[];
  const wanted = new Set(keys);
  const values: Record<string, unknown> = {};
  for (const row of rows) if (wanted.has(row.key)) values[row.key] = row.value;
  const missing = keys.filter((key) => !(key in values));
  if (missing.length > 0) throw new Error(`settings rows missing: ${missing.join(', ')}`);
  return values;
}
