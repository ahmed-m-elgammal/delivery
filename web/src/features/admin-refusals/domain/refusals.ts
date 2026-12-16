// The admin's refusals screen (0215): the decisions, the policy behind them, and
// the one correction an admin can make on a single part.
//
// Part-level throughout. Every row here is one part_outcomes decision, and the
// order's derived status appears only as a summary column for the operator -
// never as the thing a decision or a correction is keyed to.

export type Payer = 'customer' | 'platform' | 'vendor' | 'rider' | 'none';

export interface RefusalRow {
  outcomeId: string;
  at: string;
  outcome: string;
  reason: string;
  actorRole: string;
  actorName: string;
  partId: string;
  orderId: string;
  orderCode: string;
  /**
   * `orders.derived_status`, the order's own summary. It is here because the
   * dashboard wants one word beside the order number, and for nothing else:
   * a decision is the part's, and no read, filter or write below is keyed to
   * this value.
   */
  derivedStatus: string;
  customerName: string;
  /** The order's customer, the account a waiver is posted against (0215). */
  customerId: string;
  vendorNameAr: string;
  vendorNameEn: string;
  feePiasters: number;
  foodPiasters: number;
  returnablePiasters: number;
  payerFee: string | null;
  payerFood: string | null;
  payerReturnable: string | null;
}

export interface RefusalReason {
  code: string;
  nameAr: string;
  nameEn: string;
  actors: string[];
}

export interface RefusalRule {
  id: string;
  reason: string | null;
  costLine: 'delivery_fee' | 'food';
  itemClass: 'returnable' | 'non_returnable' | 'any';
  payer: string;
}

export interface RefusalPolicy {
  reasons: RefusalReason[];
  payers: Array<{ code: string; nameAr: string; nameEn: string }>;
  rules: RefusalRule[];
}

export type RefusalFailure =
  | 'notAllowed'
  | 'notRecorded'
  | 'notChangeable'
  | 'unknownReason'
  | 'unknownPayer'
  | 'invalidCostLine'
  | 'invalidItemClass'
  | 'exceedsBalance'
  | 'unavailable';

const CODES: Record<string, RefusalFailure> = {
  'admin_orders:not_admin': 'notAllowed',
  'admin_orders:not_signed_in': 'notAllowed',
  'outcome:not_recorded': 'notRecorded',
  'outcome:not_changeable': 'notChangeable',
  'outcome:unknown_reason': 'unknownReason',
  'refusal_policy:unknown_payer': 'unknownPayer',
  'refusal_policy:invalid_cost_line': 'invalidCostLine',
  'refusal_policy:invalid_item_class': 'invalidItemClass',
  'money:exceeds_balance': 'exceedsBalance',
};

/** The server's code as a failure the screen words; never the server's prose. */
export function refusalFailureFor(error: { message?: string } | null): RefusalFailure {
  const message = (error?.message ?? '').trim();
  for (const [code, failure] of Object.entries(CODES)) {
    if (message.startsWith(code)) return failure;
  }
  return 'unavailable';
}

const num = (value: unknown): number => Number(value ?? 0);
const text = (value: unknown): string => (typeof value === 'string' ? value : '');
const nameOf = (value: unknown, locale: 'ar' | 'en'): string => {
  if (!value || typeof value !== 'object') return '';
  const name = value as { ar?: string; en?: string };
  return locale === 'ar' ? name.ar ?? name.en ?? '' : name.en ?? name.ar ?? '';
};

export function parseRefusalRow(raw: Record<string, unknown>): RefusalRow {
  return {
    outcomeId: text(raw.outcome_id),
    at: text(raw.at),
    outcome: text(raw.outcome),
    reason: text(raw.reason),
    actorRole: text(raw.actor_role),
    actorName: text(raw.actor_name),
    partId: text(raw.part_id),
    orderId: text(raw.order_id),
    orderCode: text(raw.order_code),
    derivedStatus: text(raw.derived_status),
    customerName: text(raw.customer_name),
    customerId: text(raw.customer_id),
    vendorNameAr: nameOf(raw.vendor_name, 'ar'),
    vendorNameEn: nameOf(raw.vendor_name, 'en'),
    feePiasters: num(raw.fee_piasters),
    foodPiasters: num(raw.food_piasters),
    returnablePiasters: num(raw.returnable_piasters),
    payerFee: (raw.payer_fee as string | null) ?? null,
    payerFood: (raw.payer_food as string | null) ?? null,
    payerReturnable: (raw.payer_returnable as string | null) ?? null,
  };
}

export function parseRefusals(payload: unknown): RefusalRow[] {
  const rows = (payload as { rows?: unknown[] } | null)?.rows ?? [];
  return rows.map((row) => parseRefusalRow(row as Record<string, unknown>));
}

export function parsePolicy(payload: unknown): RefusalPolicy {
  const raw = (payload ?? {}) as Record<string, unknown>;
  return {
    reasons: ((raw.reasons as Record<string, unknown>[]) ?? []).map((reason) => ({
      code: text(reason.code),
      nameAr: nameOf(reason.name, 'ar'),
      nameEn: nameOf(reason.name, 'en'),
      actors: Array.isArray(reason.actors) ? (reason.actors as string[]) : [],
    })),
    payers: ((raw.payers as Record<string, unknown>[]) ?? []).map((payer) => ({
      code: text(payer.code),
      nameAr: nameOf(payer.name, 'ar'),
      nameEn: nameOf(payer.name, 'en'),
    })),
    rules: ((raw.rules as Record<string, unknown>[]) ?? []).map((rule) => ({
      id: text(rule.id),
      reason: (rule.reason as string | null) ?? null,
      costLine: (text(rule.cost_line) === 'food' ? 'food' : 'delivery_fee') as RefusalRule['costLine'],
      itemClass: (['returnable', 'non_returnable', 'any'].includes(text(rule.item_class))
        ? text(rule.item_class)
        : 'any') as RefusalRule['itemClass'],
      payer: text(rule.payer),
    })),
  };
}

/**
 * What an empty map means, said out loud.
 *
 * The map ships empty on purpose: no row is the spec, not a broken screen. The
 * screen prints these three lines under the editor so an admin reading an empty
 * table sees a policy rather than a fault.
 */
export const SPEC_DEFAULT: Array<{ costLine: string; itemClass: string; payer: Payer }> = [
  { costLine: 'delivery_fee', itemClass: 'any', payer: 'customer' },
  { costLine: 'food', itemClass: 'non_returnable', payer: 'customer' },
  // 'none' because that is what the ledger does: 0213:223-226 posts nothing for
  // food that can go back, "because the vendor keeps its food", and 0214:99
  // leaves payer_returnable null where the fee and the non-returnable food
  // default to 'customer'. The food returns to the vendor, so there is no loss
  // to place on anyone; this line said the platform absorbed it, which was
  // never true.
  { costLine: 'food', itemClass: 'returnable', payer: 'none' },
];

/**
 * What the admin typed, in piasters, or null when it is not an amount.
 *
 * A phone keyboard on an Arabic layout produces Arabic-Indic digits, and a
 * comma is what a lot of people type for a decimal. Both used to fall through
 * Number() and land on 0, which the waiver then refused in silence.
 */
export function parseEgpAmount(input: string): number | null {
  const western = input
    .trim()
    .replace(/[\u0660-\u0669]/g, (digit) => String(digit.charCodeAt(0) - 0x0660))
    .replace(/[\u06f0-\u06f9]/g, (digit) => String(digit.charCodeAt(0) - 0x06f0))
    .replace(/[\s\u00a0]/g, '')
    .replace(/[\u066b\u060c,]/g, '.');
  if (western === '' || !/^\d+(\.\d{1,2})?$/.test(western)) return null;
  const piasters = Math.round(Number(western) * 100);
  return Number.isFinite(piasters) && piasters > 0 ? piasters : null;
}

/** The three costs a decision carries, as the row shows them. */
export function costPiasters(row: RefusalRow): number {
  return row.feePiasters + row.foodPiasters + row.returnablePiasters;
}

/** The payers that took part, in the order the row prints them. */
export function payersOf(row: RefusalRow): string[] {
  return [row.payerFee, row.payerFood, row.payerReturnable].filter(
    (payer): payer is string => typeof payer === 'string' && payer.length > 0,
  );
}

/** The rule in force for one triple, or null when the spec applies. */
export function ruleFor(
  policy: RefusalPolicy,
  reason: string,
  costLine: string,
  itemClass: string,
): RefusalRule | null {
  const exact = policy.rules.find(
    (rule) => rule.reason === reason && rule.costLine === costLine && rule.itemClass === itemClass,
  );
  if (exact) return exact;
  const wildcard = policy.rules.find(
    (rule) => rule.reason === null && rule.costLine === costLine && rule.itemClass === itemClass,
  );
  return wildcard ?? null;
}
