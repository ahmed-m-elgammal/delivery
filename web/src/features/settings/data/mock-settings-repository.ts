import type { SettingValue } from '../domain/setting-definitions';
import type { SettingHistoryEntry, SettingsRepository } from '../domain/settings-repository';

/** The defaults migration 0010 seeds (and 0034, 0037 and 0043 add), for the demo build. */
export const DEMO_SETTINGS: Readonly<Record<string, SettingValue>> = {
  multi_vendor_cart_enabled: true,
  rider_self_signup_enabled: false,
  max_vendors_per_cart: 3,
  extra_vendor_fee_pct: 25,
  fee_formula: 'additive',
  commission_pct: 25,
  delivery_fee_mode: 'flat',
  base_delivery_fee: 2500,
  per_km_rate: 500,
  vendor_gap_km: 1,
  delivery_fee_rounding: 'down',
  distance_factor: 1.3,
  out_of_range_rule: 'per_distance',
  out_of_range_per_km_rate: null,
  delivery_range_km: null,
  unavailable_item_cancel_min: 3,
  vendor_alert_min: 2,
  vendor_alert_repeat_min: 2,
  refusal_flag_count: 2,
  refusal_window_days: 90,
  cancel_window_min: 5,
  scheduled_min_lead_min: 60,
  scheduled_dispatch_lead_min: 30,
  scheduled_free_cancel_before_min: 60,
  scheduled_vendor_release_min: 60,
  pickup_hold_min: 60,
  pickup_multi_vendor_enabled: false,
  rider_location_interval_s: 30,
  eta_speed_kmh: 25,
  eta_max_minutes: 240,
  popular_window_days: 30,
  new_vendor_days: 14,
  max_saved_addresses: 10,
  max_branch_closures: 200,
  branding_uploads_per_day: 10,
  help_whatsapp_number: null,
};

const DEMO_ADMIN_NAME = 'Ali';

/** A fresh in-memory store, so tests and the demo each start from the defaults. */
export function createMockSettingsRepository(): SettingsRepository {
  const values: Record<string, SettingValue> = { ...DEMO_SETTINGS };
  const log: SettingHistoryEntry[] = [];
  return {
    load: () => Promise.resolve({ ...values }),
    save(changes) {
      for (const [key, value] of Object.entries(changes)) {
        if ((values[key] ?? null) === value) continue;
        log.unshift({
          id: log.length + 1,
          key,
          oldValue: values[key] ?? null,
          newValue: value,
          changedBy: DEMO_ADMIN_NAME,
          at: new Date().toISOString(),
        });
        values[key] = value;
      }
      return Promise.resolve();
    },
    history: () => Promise.resolve([...log]),
  };
}
