// Vendor-facing settings the dashboard reads. Rule 5 of AGENTS.md: these are
// rows in the settings table (admin-editable), never constants in a screen.
// The values below are the documented defaults, used until the settings API
// is wired (tasks.md 3.10 / 4.7).
export interface VendorSettings {
  /** Minutes before the backstop alert to Marketak (vendor_alert_min, 2). */
  vendorAlertMinutes: number;
  /** Minutes between repeats of the alert (vendor_alert_repeat_min, 2). */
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
  secondOrderAfterMs: 26000,
};
