// Vendor-facing settings the dashboard reads. Rule 5 of AGENTS.md: these are
// rows in the settings table (admin-editable), never constants in a screen.
// The values below are the documented defaults, used until the settings API
// is wired (tasks.md 3.10 / 4.7).
export interface VendorSettings {
  /** Minutes before the backstop alert to Marketak (vendor_alert_min, 2). */
  vendorAlertMinutes: number;
  /**
   * Minutes between repeats of the alert (vendor_alert_repeat_min, 2). The
   * board's ring no longer reads it: the ring runs the whole accept window
   * (vendorAlertMinutes) the way a phone rings. The key stays because the
   * server sweeper (0056) still repeats the push alert on it and the admin
   * settings screen still edits it.
   */
  vendorAlertRepeatMinutes: number;
  /** Fallback preparation time when a branch has none (minutes). */
  defaultPrepMinutes: number;
  /**
   * Seconds left to accept at which a card switches to the urgent treatment.
   * A display threshold, not a server rule: half of the alert window.
   */
  vendorAlertUrgentSeconds: number;
}

export const vendorSettings: VendorSettings = {
  vendorAlertMinutes: 2,
  vendorAlertRepeatMinutes: 2,
  defaultPrepMinutes: 15,
  vendorAlertUrgentSeconds: 60,
};

/** Demo-only pacing for the mock order stream. Not a business setting. */
export const demoPacing = {
  newOrderAfterMs: 7000,
};

/** One row of the settings table as the vendor screens read it. */
export interface VendorSettingsRow {
  key: string;
  value: unknown;
}

/** The keys the vendor screens read. Anything else is an admin concern. */
export const VENDOR_SETTING_KEYS = ['vendor_alert_min', 'vendor_alert_repeat_min', 'default_prep_min'];

/** A jsonb number arrives as a number or as a string; both mean the same thing. */
function minutes(value: unknown, fallback: number): number {
  const parsed = Number(typeof value === 'object' && value !== null ? NaN : value);
  return Number.isFinite(parsed) && parsed > 0 ? parsed : fallback;
}

/**
 * The settings the vendor board runs on, read from the settings table so an
 * admin change reaches the screens without a deploy (rule 5). A key that is
 * missing, null or not a positive number keeps its documented default.
 */
export function parseVendorSettings(rows: VendorSettingsRow[]): VendorSettings {
  const byKey = new Map(rows.map((row) => [row.key, row.value]));
  const alertMinutes = minutes(byKey.get('vendor_alert_min'), vendorSettings.vendorAlertMinutes);
  return {
    vendorAlertMinutes: alertMinutes,
    vendorAlertRepeatMinutes: minutes(
      byKey.get('vendor_alert_repeat_min'),
      vendorSettings.vendorAlertRepeatMinutes,
    ),
    defaultPrepMinutes: minutes(byKey.get('default_prep_min'), vendorSettings.defaultPrepMinutes),
    // the card turns urgent halfway to the alert, never sooner than 30 seconds
    vendorAlertUrgentSeconds: Math.max(30, Math.round((alertMinutes * 60) / 2)),
  };
}
