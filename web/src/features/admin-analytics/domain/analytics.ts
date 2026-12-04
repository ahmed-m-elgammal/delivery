// Admin analytics: the money truth behind Ali's owner questions. Every figure
// comes from the ledger through the 0068 RPCs, so what a card shows equals what
// the settlement screen shows. All amounts are integer piasters.

export type KpiPeriod = 'today' | '7d' | '30d';
export const KPI_PERIODS: KpiPeriod[] = ['today', '7d', '30d'];
export const DEFAULT_PERIOD: KpiPeriod = '7d';

export interface CashRider {
  riderId: string;
  name: string;
  phone: string | null;
  balancePiasters: number;
  /** When the money this rider still holds first came in, or null when they hold none. */
  oldestAt: string | null;
  ageHours: number | null;
  openParts: number;
}

export interface CashVendor {
  vendorId: string;
  nameAr: string;
  nameEn: string;
  balancePiasters: number;
  oldestAt: string | null;
  ageHours: number | null;
}

export interface CashPosition {
  asOf: string;
  riders: CashRider[];
  vendors: CashVendor[];
  customers: { debtPiasters: number; count: number; oldestAt: string | null };
  totals: { riderCashPiasters: number; vendorOwedPiasters: number; customerDebtPiasters: number };
  /**
   * Cash that has sat too long: rider cash older than ageHours, plus what
   * customers still owe. Vendor money owed is a memo, never part of the risk.
   */
  atRisk: {
    ageHours: number;
    riderCashPiasters: number;
    customerDebtPiasters: number;
    totalPiasters: number;
    vendorOwedMemoPiasters: number;
  };
}

export interface RevenueDay {
  day: string;
  commissionPiasters: number;
  /** Stored negative in the ledger; it reads as a cost. */
  promoCostPiasters: number;
  netPiasters: number;
}

export interface RevenueFigures {
  period: KpiPeriod;
  fromAt: string;
  toAt: string;
  commissionPiasters: number;
  promoCostPiasters: number;
  netPiasters: number;
  deliveryFeesPiasters: number;
  riderEarningsPiasters: number;
  /** Included in the commission, but a refusal fee is not always collected. */
  refusalCommissionPiasters: number;
  /** Own-rider orders took a delivery fee the ledger never booked. */
  ownRiderFeesUnrecordedPiasters: number;
  /** Orders on hold (a flagged customer not yet confirmed) are left out of every figure. */
  held: number;
  byDay: RevenueDay[];
}

export interface Revenue extends RevenueFigures {
  /** The same figures over the window just before this one, or null when the server sent none. */
  previous: RevenueFigures | null;
}

export interface RiderEconomicsRow {
  riderId: string;
  name: string;
  deliveries: number;
  feeOrders: number;
  feesCollectedPiasters: number;
  earningsPiasters: number;
  commissionPiasters: number;
  avgFeePiasters: number;
  avgEarningPiasters: number;
  cashHeldPiasters: number;
}

export interface RiderEconomics {
  period: KpiPeriod;
  riders: RiderEconomicsRow[];
}

export type AnalyticsFailure = 'notAllowed' | 'badPeriod' | 'failed';

export class AnalyticsError extends Error {
  readonly code: AnalyticsFailure;
  constructor(code: AnalyticsFailure) {
    super(`analytics:${code}`);
    this.code = code;
  }
}

export function analyticsFailureFor(error: { code?: string; message?: string } | null): AnalyticsFailure {
  if (!error) return 'failed';
  if (error.code === '42501') return 'notAllowed';
  const message = error.message ?? '';
  if (message.includes('admin_kpi:invalid_period')) return 'badPeriod';
  if (message.includes('not_admin') || message.includes('not_signed_in')) return 'notAllowed';
  return 'failed';
}

/** JSON numbers, and the strings a bigint can arrive as, read the same. */
function num(value: unknown): number {
  const parsed = typeof value === 'string' ? Number(value) : value;
  return typeof parsed === 'number' && Number.isFinite(parsed) ? parsed : 0;
}

function text(value: unknown): string {
  return typeof value === 'string' ? value : '';
}

function maybeText(value: unknown): string | null {
  return typeof value === 'string' && value !== '' ? value : null;
}

function nameOf(value: unknown): { ar: string; en: string } {
  const name = (value ?? {}) as { ar?: unknown; en?: unknown };
  const ar = text(name.ar);
  const en = text(name.en);
  return { ar: ar || en, en: en || ar };
}

function record(value: unknown): Record<string, unknown> {
  return (value ?? {}) as Record<string, unknown>;
}

function list(value: unknown): Record<string, unknown>[] {
  return Array.isArray(value) ? (value as Record<string, unknown>[]) : [];
}

export function parseCashPosition(json: unknown): CashPosition {
  const root = record(json);
  const totals = record(root.totals);
  const atRisk = record(root.at_risk);
  const customers = record(root.customers);

  const riders: CashRider[] = list(root.riders).map((row) => ({
    riderId: text(row.rider_id),
    name: text(row.name),
    phone: maybeText(row.phone),
    balancePiasters: num(row.balance),
    oldestAt: maybeText(row.oldest_at),
    ageHours: row.age_hours === null || row.age_hours === undefined ? null : num(row.age_hours),
    openParts: num(row.open_parts),
  }));

  const vendors: CashVendor[] = list(root.vendors).map((row) => {
    const name = nameOf(row.name);
    return {
      vendorId: text(row.vendor_id),
      nameAr: name.ar,
      nameEn: name.en,
      balancePiasters: num(row.balance),
      oldestAt: maybeText(row.oldest_at),
      ageHours: row.age_hours === null || row.age_hours === undefined ? null : num(row.age_hours),
    };
  });

  return {
    asOf: text(root.as_of),
    riders,
    vendors,
    customers: {
      debtPiasters: num(customers.debt),
      count: num(customers.count),
      oldestAt: maybeText(customers.oldest_at),
    },
    totals: {
      riderCashPiasters: num(totals.rider_cash),
      vendorOwedPiasters: num(totals.vendor_owed),
      customerDebtPiasters: num(totals.customer_debt),
    },
    atRisk: {
      ageHours: num(atRisk.age_hours),
      riderCashPiasters: num(atRisk.rider_cash),
      customerDebtPiasters: num(atRisk.customer_debt),
      totalPiasters: num(atRisk.total),
      vendorOwedMemoPiasters: num(atRisk.vendor_owed_memo),
    },
  };
}

function revenueFigures(root: Record<string, unknown>): RevenueFigures {
  const byDay: RevenueDay[] = list(root.by_day).map((row) => ({
    day: text(row.day),
    commissionPiasters: num(row.commission),
    promoCostPiasters: num(row.promo_cost),
    netPiasters: num(row.net),
  }));
  return {
    period: (text(root.period) || DEFAULT_PERIOD) as KpiPeriod,
    fromAt: text(root.from_at),
    toAt: text(root.to_at),
    commissionPiasters: num(root.commission),
    promoCostPiasters: num(root.promo_cost),
    netPiasters: num(root.net),
    deliveryFeesPiasters: num(root.delivery_fees),
    riderEarningsPiasters: num(root.rider_earnings),
    refusalCommissionPiasters: num(root.refusal_commission),
    ownRiderFeesUnrecordedPiasters: num(root.own_rider_fees_unrecorded),
    held: num(root.held),
    byDay,
  };
}

export function parseRevenue(json: unknown): Revenue {
  const root = record(json);
  const previous = root.previous;
  return {
    ...revenueFigures(root),
    previous: previous === null || previous === undefined ? null : revenueFigures(record(previous)),
  };
}

export function parseRiderEconomics(json: unknown): RiderEconomics {
  const root = record(json);
  const riders: RiderEconomicsRow[] = list(root.riders).map((row) => ({
    riderId: text(row.rider_id),
    name: text(row.name),
    deliveries: num(row.deliveries),
    feeOrders: num(row.fee_orders),
    feesCollectedPiasters: num(row.fees_collected),
    earningsPiasters: num(row.earnings),
    commissionPiasters: num(row.commission),
    avgFeePiasters: num(row.avg_fee),
    avgEarningPiasters: num(row.avg_earning),
    cashHeldPiasters: num(row.cash_held),
  }));
  return { period: (text(root.period) || DEFAULT_PERIOD) as KpiPeriod, riders };
}

/** True when the ledger has nothing to show for this window yet. */
export function revenueIsEmpty(revenue: Revenue): boolean {
  return (
    revenue.commissionPiasters === 0 &&
    revenue.promoCostPiasters === 0 &&
    revenue.riderEarningsPiasters === 0 &&
    revenue.byDay.every((day) => day.commissionPiasters === 0 && day.promoCostPiasters === 0)
  );
}

/** True when nobody holds money and nobody owes any. */
export function cashIsEmpty(cash: CashPosition): boolean {
  return (
    cash.riders.length === 0 &&
    cash.vendors.length === 0 &&
    cash.customers.debtPiasters === 0
  );
}
