/**
 * The words the audit screen uses for a diff key and for a value that is null on
 * purpose. Pure data, kept beside the screen's other lists rather than in
 * audit.ts: describeDiff needs the labels but the file is easier to read without
 * seventy lines of literals between it and its callers.
 */

/** The diff keys the dashboard writes, each with the label the screen shows. */
export const DIFF_KEY_LABELS: Record<string, string> = {
  part_id: 'admin.audit.key.part_id',
  order_id: 'admin.audit.key.order_id',
  reason: 'admin.audit.key.reason',
  // 0340: an announcement says how many phones it reached and when it goes
  reach: 'admin.audit.key.reach',
  scheduled_for: 'admin.audit.key.scheduled_for',
  image: 'admin.audit.key.image',
  rider_id: 'admin.audit.key.rider_id',
  parts: 'admin.audit.key.parts',
  // 0145: what a settle and a payout write
  account_type: 'admin.audit.key.account_type',
  account_id: 'admin.audit.key.account_id',
  amount: 'admin.audit.key.amount',
  method: 'admin.audit.key.method',
  // 0237: settling a shift names the shift it closed and which way the money
  // went
  shift_id: 'admin.audit.key.shift_id',
  direction: 'admin.audit.key.direction',
  // 0146: a settings change writes what it was and what it became
  old: 'admin.audit.key.old',
  new: 'admin.audit.key.new',
  // 0208/0210: the vendor and rider actions. A key with no label here is shown
  // as its raw code, and in an Arabic row that is an English identifier in the
  // middle of a sentence. tests/adminAuditDiffKeys.test.ts reads every key the
  // migrations can write and fails on one that is missing, so this list is not
  // maintained by memory.
  vendor_id: 'admin.audit.key.vendor_id',
  user_id: 'admin.audit.key.user_id',
  role: 'admin.audit.key.role',
  old_role: 'admin.audit.key.old_role',
  slug: 'admin.audit.key.slug',
  type_code: 'admin.audit.key.type_code',
  delivery_mode: 'admin.audit.key.delivery_mode',
  // 0316: the auto-confirm flag, what it was and what it became
  auto_confirm: 'admin.audit.key.auto_confirm',
  old_auto_confirm: 'admin.audit.key.old_auto_confirm',
  // 0315: a failed automatic step says what went wrong, in the trail
  sqlstate: 'admin.audit.key.sqlstate',
  message: 'admin.audit.key.message',
  commission_pct: 'admin.audit.key.commission_pct',
  name_changed: 'admin.audit.key.name_changed',
  supports_pickup: 'admin.audit.key.supports_pickup',
  // 0238: an edit says what the type, the delivery mode and both names were
  old_type_code: 'admin.audit.key.old_type_code',
  old_delivery_mode: 'admin.audit.key.old_delivery_mode',
  name_ar: 'admin.audit.key.name_ar',
  old_name_ar: 'admin.audit.key.old_name_ar',
  name_en: 'admin.audit.key.name_en',
  old_name_en: 'admin.audit.key.old_name_en',
  // 0239: a password reset names the login it was set on, by its address
  owner_email: 'admin.audit.key.owner_email',
  requested_at: 'admin.audit.key.requested_at',
  // 0212-0218: a refusal decision, the policy, the override and the waiver
  outcome: 'admin.audit.key.outcome',
  actor_role: 'admin.audit.key.actor_role',
  from_status: 'admin.audit.key.from_status',
  note: 'admin.audit.key.note',
  cleared: 'admin.audit.key.cleared',
  cost_line: 'admin.audit.key.cost_line',
  item_class: 'admin.audit.key.item_class',
  payer: 'admin.audit.key.payer',
  customer: 'admin.audit.key.customer',
  balance_before: 'admin.audit.key.balance_before',
  money_moved: 'admin.audit.key.money_moved',
  old_reason: 'admin.audit.key.old_reason',
  new_reason: 'admin.audit.key.new_reason',
  old_payers: 'admin.audit.key.old_payers',
  new_payers: 'admin.audit.key.new_payers',
  // 0221: a correction names the order-level lines the part never held
  order_lines_not_posted: 'admin.audit.key.order_lines_not_posted',
  // older than this screen, and still on the trail: promos, rider decisions,
  // a confirmed order
  code: 'admin.audit.key.code',
  applies_to: 'admin.audit.key.applies_to',
  discount_type: 'admin.audit.key.discount_type',
  value: 'admin.audit.key.value',
  max_discount: 'admin.audit.key.max_discount',
  total_limit: 'admin.audit.key.total_limit',
  reuse_mode: 'admin.audit.key.reuse_mode',
  expires_at: 'admin.audit.key.expires_at',
  starts_at: 'admin.audit.key.starts_at',
  active: 'admin.audit.key.active',
  from: 'admin.audit.key.from',
  to: 'admin.audit.key.to',
  status_from: 'admin.audit.key.status_from',
  status_to: 'admin.audit.key.status_to',
  previous_status: 'admin.audit.key.previous_status',
  by: 'admin.audit.key.by',
  released_by: 'admin.audit.key.released_by',
  parts_auto_accepted: 'admin.audit.key.parts_auto_accepted',
  source: 'admin.audit.key.source',
  request_generation: 'admin.audit.key.request_generation',
  decision_revision: 'admin.audit.key.decision_revision',
  overrode_decision: 'admin.audit.key.overrode_decision',
  // 0204/0206: a role code redeemed or created, and the route a rider came in
  // by. These were merged before this guard existed, so they read as raw codes
  // in both languages until it looked.
  code_id: 'admin.audit.key.code_id',
  uses: 'admin.audit.key.uses',
  via: 'admin.audit.key.via',
};

/**
 * A key whose value is null on purpose says so in words. The unlink writes
 * `vendor_id: null` and that row is the whole point of the unlink; dropping the
 * key left the row saying "no details recorded", so the trail could not tell a
 * link from an unlink. Anything not named here falls back to a plain "Nothing",
 * which is what an empty before/after on a settings change means.
 */
/**
 * The three cost lines a refusal decision's payers array is keyed to, in the
 * order 0216 writes them (fee, food, returnable food). A payer alone does not
 * say what it pays for, so the screen pairs the two.
 */
export const COST_LINE_LABELS: Record<string, string> = {
  delivery_fee: 'admin.audit.costLine.delivery_fee',
  food: 'admin.audit.costLine.food',
  returnable: 'admin.audit.costLine.returnable',
};

/** The four accounts a decision can put a cost on (refusal_payers, 0212). */
export const PAYER_LABELS: Record<string, string> = {
  customer: 'admin.audit.payer.customer',
  platform: 'admin.audit.payer.platform',
  vendor: 'admin.audit.payer.vendor',
  rider: 'admin.audit.payer.rider',
};

/** ledger_entries.account_type (0008:6). */
export const ACCOUNT_LABELS: Record<string, string> = {
  customer: 'admin.audit.account.customer',
  platform: 'admin.audit.account.platform',
  vendor: 'admin.audit.account.vendor',
  rider: 'admin.audit.account.rider',
};

/** ledger_entries.entry_type (0024:18-21). An unknown code reads as words. */
export const ENTRY_TYPE_LABELS: Record<string, string> = {
  cash_collected: 'admin.audit.entryType.cash_collected',
  rider_earning: 'admin.audit.entryType.rider_earning',
  vendor_food_due: 'admin.audit.entryType.vendor_food_due',
  platform_fee: 'admin.audit.entryType.platform_fee',
  refusal_fee: 'admin.audit.entryType.refusal_fee',
  refusal_food_due: 'admin.audit.entryType.refusal_food_due',
  promo_cost: 'admin.audit.entryType.promo_cost',
  settlement: 'admin.audit.entryType.settlement',
  adjustment: 'admin.audit.entryType.adjustment',
};

export const DIFF_NULL_LABELS: Record<string, string> = {
  vendor_id: 'admin.audit.none.vendor_id',
};

export const DIFF_NULL_FALLBACK = 'admin.audit.none';

/**
 * Reason codes the server may write. A reason an admin typed is free text and
 * shows as written: only these known codes get a translated label.
 */
export const REASON_LABELS: Record<string, string> = {
  customer_refused: 'admin.audit.reason.customer_refused',
  vendor_closed: 'admin.audit.reason.vendor_closed',
  out_of_stock: 'admin.audit.reason.out_of_stock',
  wrong_address: 'admin.audit.reason.wrong_address',
};

export function diffKeyLabel(key: string): string | null {
  return DIFF_KEY_LABELS[key] ?? null;
}

export function reasonLabel(value: string): string | null {
  return REASON_LABELS[value] ?? null;
}
