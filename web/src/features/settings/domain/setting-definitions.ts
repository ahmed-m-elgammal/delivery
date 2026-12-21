// What the admin Settings screen can edit (tasks.md 3.10, AGENTS.md rule 5).
// Every key here also has a row in setting_rules (migration 0049), which is the
// server's check of the same bounds; web/tests/adminSettings.test.ts fails when
// the two lists drift. Labels and hints live in the translation files under
// admin.settings.s.<key>.label and .hint, never here.

export type SettingKind =
  | 'bool'
  | 'int'
  | 'number'
  | 'piasters'
  | 'choice'
  | 'phone'
  /** A USSD string with {price} and {number} in it (0251). */
  | 'template'
  /** An endpoint the server posts to: http(s), no spaces (0251). */
  | 'url';

/** The saved value of one setting. null means "not set". */
export type SettingValue = boolean | number | string | null;

export type SettingGroup =
  | 'flags'
  | 'delivery'
  | 'commission'
  | 'orders'
  | 'scheduled'
  | 'discovery'
  | 'limits'
  /** Owned by the Wallets tab, never rendered by this screen. */
  | 'wallet';

export type SettingUnit = 'percent' | 'minutes' | 'days' | 'km' | 'seconds' | 'kmh' | 'factor' | 'none';

export interface SettingDefinition {
  key: string;
  group: SettingGroup;
  kind: SettingKind;
  /** Bounds for int, number and piasters. For piasters they are piasters. */
  min?: number;
  max?: number;
  /** Allowed values of a choice, in display order. */
  options?: ReadonlyArray<string | number>;
  /** The setting may be empty (not set yet). */
  nullable?: boolean;
  /**
   * Defined, seeded, validated and saved, and read by nothing yet: the control is
   * shown with its bounds but cannot be changed, and the screen says so instead of
   * promising an effect the product does not have (finding 4). Take the flag off
   * when the thing that reads it is built, and tools/check_settings_read.py will
   * stop needing the key on its own list.
   */
  notLive?: boolean;
  unit: SettingUnit;
}

export const SETTING_GROUPS: ReadonlyArray<SettingGroup> = [
  'flags',
  'delivery',
  'commission',
  'orders',
  'scheduled',
  'discovery',
  'limits',
];

const def = (
  key: string,
  group: SettingGroup,
  kind: SettingKind,
  unit: SettingUnit,
  rest: Partial<SettingDefinition> = {},
): SettingDefinition => ({ key, group, kind, unit, ...rest });

export const SETTING_DEFINITIONS: ReadonlyArray<SettingDefinition> = [
  def('delivery_fee_mode', 'delivery', 'choice', 'none', { options: ['flat', 'per_distance'] }),
  def('base_delivery_fee', 'delivery', 'piasters', 'none', { min: 0, max: 100000 }),
  def('per_km_rate', 'delivery', 'piasters', 'none', { min: 0, max: 100000 }),
  def('vendor_gap_km', 'delivery', 'number', 'km', { min: 0, max: 50 }),
  def('distance_factor', 'delivery', 'number', 'factor', { min: 1, max: 3 }),
  def('delivery_fee_rounding', 'delivery', 'choice', 'none', { options: ['down', 'up'] }),
  def('out_of_range_rule', 'delivery', 'choice', 'none', { options: ['per_distance', 'double'] }),
  def('out_of_range_per_km_rate', 'delivery', 'piasters', 'none', { min: 0, max: 100000, nullable: true }),
  def('delivery_range_km', 'delivery', 'number', 'km', { min: 1, max: 200, nullable: true }),
  def('commission_pct', 'commission', 'number', 'percent', { min: 0, max: 100 }),

  def('multi_vendor_cart_enabled', 'flags', 'bool', 'none'),
  def('rider_self_signup_enabled', 'flags', 'bool', 'none'),
  def('max_vendors_per_cart', 'commission', 'choice', 'none', { options: [3, 5] }),
  def('extra_vendor_fee_pct', 'commission', 'number', 'percent', { min: 0, max: 100 }),
  def('fee_formula', 'commission', 'choice', 'none', { options: ['additive', 'compounding'] }),
  def('pickup_multi_vendor_enabled', 'flags', 'bool', 'none'),

  def('cancel_window_min', 'orders', 'int', 'minutes', { min: 0, max: 60 }),
  def('unavailable_item_cancel_min', 'orders', 'int', 'minutes', { notLive: true, min: 1, max: 60 }),
  def('vendor_alert_min', 'orders', 'int', 'minutes', { min: 1, max: 30 }),
  def('vendor_alert_repeat_min', 'orders', 'int', 'minutes', { min: 1, max: 30 }),
  def('refusal_flag_count', 'orders', 'int', 'none', { min: 1, max: 20 }),
  def('refusal_window_days', 'orders', 'int', 'days', { min: 1, max: 365 }),

  def('scheduled_min_lead_min', 'scheduled', 'int', 'minutes', { notLive: true, min: 0, max: 1440 }),
  def('scheduled_dispatch_lead_min', 'scheduled', 'int', 'minutes', { notLive: true, min: 0, max: 720 }),
  def('scheduled_free_cancel_before_min', 'scheduled', 'int', 'minutes', { notLive: true, min: 0, max: 1440 }),
  def('scheduled_vendor_release_min', 'scheduled', 'int', 'minutes', { notLive: true, min: 0, max: 1440 }),
  def('pickup_hold_min', 'scheduled', 'int', 'minutes', { notLive: true, min: 1, max: 1440 }),

  def('rider_location_interval_s', 'discovery', 'int', 'seconds', { min: 5, max: 300, nullable: true }),
  def('eta_speed_kmh', 'discovery', 'number', 'kmh', { min: 5, max: 100 }),
  def('eta_max_minutes', 'discovery', 'int', 'minutes', { min: 30, max: 1440 }),
  def('popular_window_days', 'discovery', 'int', 'days', { min: 1, max: 365 }),
  def('new_vendor_days', 'discovery', 'int', 'days', { min: 1, max: 365 }),

  def('max_saved_addresses', 'limits', 'int', 'none', { min: 1, max: 50 }),
  def('max_branch_closures', 'limits', 'int', 'none', { min: 1, max: 1000 }),
  def('branding_uploads_per_day', 'limits', 'int', 'none', { min: 1, max: 100 }),
  def('help_whatsapp_number', 'limits', 'phone', 'none', { nullable: true }),
];

export function definitionsFor(group: SettingGroup): SettingDefinition[] {
  return SETTING_DEFINITIONS.filter((item) => item.group === group);
}

/**
 * The settings the Wallets tab owns (features/admin-wallets). They are not in
 * SETTING_DEFINITIONS, because this screen does not render them: their own tab
 * does. They are defined here all the same, because the change log reads a key's
 * label and its kind through definitionFor, and a change made on the Wallets tab
 * has to read there as a name and a value rather than as a raw key.
 *
 * Bounds are deliberately absent. The Wallets tab reads each key's bounds from
 * setting_rules when it loads, so there is one source for them instead of a copy
 * here that could drift from what the server enforces.
 */
export const WALLET_SETTING_DEFINITIONS: ReadonlyArray<SettingDefinition> = [
  { key: 'wallet_payment_number', group: 'wallet', kind: 'phone', unit: 'none' },
  { key: 'wallet_payment_ussd_template', group: 'wallet', kind: 'template', unit: 'none' },
  { key: 'wallet_overflow_number', group: 'wallet', kind: 'phone', unit: 'none', nullable: true },
  { key: 'wallet_customer_payments_enabled', group: 'wallet', kind: 'bool', unit: 'none' },
  { key: 'wallet_daily_cap', group: 'wallet', kind: 'piasters', unit: 'none' },
  { key: 'wallet_monthly_cap', group: 'wallet', kind: 'piasters', unit: 'none' },
];

export function definitionFor(key: string): SettingDefinition | undefined {
  return (
    SETTING_DEFINITIONS.find((item) => item.key === key) ??
    WALLET_SETTING_DEFINITIONS.find((item) => item.key === key)
  );
}
