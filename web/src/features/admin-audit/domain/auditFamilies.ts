// The trail's actions, grouped the way the work is grouped. A table of codes
// rather than logic, kept beside auditLabels.ts: audit.ts is held to the
// 350-line rule, and this list grows with every action the console learns to
// write.

/**
 * The actions grouped the way the work is grouped: an order problem, a rider,
 * money handed over, or the rules themselves. The filter offers these families
 * instead of fourteen loose codes, and the row says which one it belongs to.
 */
export type AuditFamily = 'orders' | 'riders' | 'vendors' | 'money' | 'settings';

export const AUDIT_FAMILIES: ReadonlyArray<{
  family: AuditFamily;
  actions: ReadonlyArray<string>;
}> = [
  {
    family: 'orders',
    actions: ['admin_cancel_order', 'admin_record_refusal', 'auto_confirm_failed'],
  },
  {
    family: 'riders',
    actions: [
      'admin_assign_rider',
      'rider_requested',
      'rider_request_cancelled',
      'rider_approved',
      'rider_rejected',
      'rider_revoked',
      'rider_restored',
      'rider_added_by_admin',
      'rider_account_deleted',
      'admin_link_rider',
      'admin_clear_account_deletion',
      'rider_released_from_hold',
    ],
  },
  {
    family: 'vendors',
    actions: [
      'admin_set_vendor_status', 'admin_assign_vendor_staff',
      'admin_create_vendor', 'admin_update_vendor',
      'admin_edit_vendor', 'admin_reset_vendor_password', 'admin_rename_category',
      'migration_0240_seed_branch_hours',
    ],
  },
  { family: 'money', actions: ['admin_settle', 'admin_payout'] },
  {
    family: 'settings',
    // 0340: writing an announcement, calling one back, and the refusal when no
    // phone was registered to take it
    actions: [
      'settings_changed', 'announcement_send', 'announcement_cancel',
      'announcement_refused',
    ],
  },
];
