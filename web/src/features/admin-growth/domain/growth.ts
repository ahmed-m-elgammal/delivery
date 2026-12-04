// Admin growth: whether promos pay for themselves, what each vendor is worth,
// and whether customers come back. Figures come from the 0070 RPCs
// admin_promo_effect, admin_vendor_margin and admin_customer_trend. Money is
// integer piasters; shares and rates are percentages; null means "needs data".

import { DEFAULT_PERIOD, type KpiPeriod } from '../../admin-analytics/domain/analytics.ts';

export interface PromoRow {
  promoId: string;
  code: string;
  uses: number;
  costPiasters: number;
  customers: number;
  ordersAfter: number;
  repeatCustomers: number;
  /** Null when the promo has no customers yet: the screen says "needs data". */
  repeatRate: number | null;
  /** The repeat rate of customers whose first delivered order used no promo. */
  baselineRepeatRate: number | null;
}

export interface PromoFigures {
  period: KpiPeriod;
  /** Days after a first promo order during which a later order counts as a repeat. */
  windowDays: number;
  promos: PromoRow[];
  total: {
    costPiasters: number;
    uses: number;
    customers: number;
    repeatRate: number | null;
    /** Customers whose repeat window is still open: their answer is not in yet. */
    openWindowCustomers: number;
    baselineCustomers: number;
    baselineRepeatRate: number | null;
  };
}

export interface PromoEffect extends PromoFigures {
  /** The same figures over the window just before this one, or null when the server sent none. */
  previous: PromoFigures | null;
}

export interface VendorMarginRow {
  vendorId: string;
  nameAr: string;
  nameEn: string;
  /** Sales before any discount. */
  gmvPiasters: number;
  vendorDiscountPiasters: number;
  promoDiscountPiasters: number;
  /** What the vendor is owed: sales minus their own discounts. */
  payablePiasters: number;
  /** Refused food the platform already paid the vendor for. */
  refusalFoodPaidPiasters: number;
  /** The platform's commission, split across the order's parts. */
  commissionAllocatedPiasters: number;
  /** Commission minus the promo discount the platform funded for this vendor. */
  platformMarginPiasters: number;
}

export interface VendorFigures {
  period: KpiPeriod;
  vendors: VendorMarginRow[];
  top3: {
    vendors: { vendorId: string; nameAr: string; nameEn: string; gmvPiasters: number; commissionPiasters: number }[];
    /** Null when there are no sales in the window: the screen says "needs data". */
    gmvShare: number | null;
    revenueShare: number | null;
    restGmvShare: number | null;
    restRevenueShare: number | null;
  };
}

export interface VendorMargin extends VendorFigures {
  /** The same figures over the window just before this one, or null when the server sent none. */
  previous: VendorFigures | null;
}

export interface TrendDay {
  day: string;
  orders: number;
  customers: number;
  newCustomers: number;
  repeatOrders: number;
  aovPiasters: number;
  aovWithFeePiasters: number;
  ordersPerActive: number;
}

export interface TrendFigures {
  period: KpiPeriod;
  byDay: TrendDay[];
  totals: {
    orders: number;
    customers: number;
    newCustomers: number;
    repeatOrders: number;
    /** Null when there are no new customers to measure: the screen says "needs data". */
    repeatRate30d: number | null;
    repeatRate60d: number | null;
    /** New customers whose 30-day window is still open. */
    newOpen30d: number;
    aovPiasters: number;
    aovWithFeePiasters: number;
    ordersPerActive: number;
  };
}

export interface CustomerTrend extends TrendFigures {
  /** The same figures over the window just before this one, or null when the server sent none. */
  previous: TrendFigures | null;
}

function num(value: unknown): number {
  const parsed = typeof value === 'string' ? Number(value) : value;
  return typeof parsed === 'number' && Number.isFinite(parsed) ? parsed : 0;
}

function maybeNum(value: unknown): number | null {
  if (value === null || value === undefined) return null;
  const parsed = typeof value === 'string' ? Number(value) : value;
  return typeof parsed === 'number' && Number.isFinite(parsed) ? parsed : null;
}

function text(value: unknown): string {
  return typeof value === 'string' ? value : '';
}

function record(value: unknown): Record<string, unknown> {
  return (value ?? {}) as Record<string, unknown>;
}

function list(value: unknown): Record<string, unknown>[] {
  return Array.isArray(value) ? (value as Record<string, unknown>[]) : [];
}

function nameOf(value: unknown): { ar: string; en: string } {
  const name = (value ?? {}) as { ar?: unknown; en?: unknown };
  const ar = text(name.ar);
  const en = text(name.en);
  return { ar: ar || en, en: en || ar };
}

function periodOf(value: unknown): KpiPeriod {
  const period = text(value);
  return period === 'today' || period === '7d' || period === '30d' ? period : DEFAULT_PERIOD;
}

function previousOf<T>(root: Record<string, unknown>, parse: (root: Record<string, unknown>) => T): T | null {
  const previous = root.previous;
  if (previous === null || previous === undefined) return null;
  return parse(record(previous));
}

function promoFigures(root: Record<string, unknown>): PromoFigures {
  const total = record(root.total);
  return {
    period: periodOf(root.period),
    windowDays: num(root.window_days),
    promos: list(root.promos).map((row) => ({
      promoId: text(row.promo_id),
      code: text(row.code),
      uses: num(row.uses),
      costPiasters: num(row.cost_piasters),
      customers: num(row.customers),
      ordersAfter: num(row.orders_after),
      repeatCustomers: num(row.repeat_customers),
      repeatRate: maybeNum(row.repeat_rate),
      baselineRepeatRate: maybeNum(row.baseline_repeat_rate),
    })),
    total: {
      costPiasters: num(total.cost),
      uses: num(total.uses),
      customers: num(total.customers),
      repeatRate: maybeNum(total.repeat_rate),
      openWindowCustomers: num(total.open_window_customers),
      baselineCustomers: num(total.baseline_customers),
      baselineRepeatRate: maybeNum(total.baseline_repeat_rate),
    },
  };
}

export function parsePromoEffect(json: unknown): PromoEffect {
  const root = record(json);
  return { ...promoFigures(root), previous: previousOf(root, promoFigures) };
}

function vendorFigures(root: Record<string, unknown>): VendorFigures {
  const top3 = record(root.top3);
  return {
    period: periodOf(root.period),
    vendors: list(root.vendors).map((row) => {
      const name = nameOf(row.name);
      return {
        vendorId: text(row.vendor_id),
        nameAr: name.ar,
        nameEn: name.en,
        gmvPiasters: num(row.gmv),
        vendorDiscountPiasters: num(row.vendor_discount),
        promoDiscountPiasters: num(row.promo_discount),
        payablePiasters: num(row.payable),
        refusalFoodPaidPiasters: num(row.refusal_food_paid),
        commissionAllocatedPiasters: num(row.commission_allocated),
        platformMarginPiasters: num(row.platform_margin),
      };
    }),
    top3: {
      vendors: list(top3.vendors).map((row) => {
        const name = nameOf(row.name);
        return {
          vendorId: text(row.vendor_id),
          nameAr: name.ar,
          nameEn: name.en,
          gmvPiasters: num(row.gmv),
          commissionPiasters: num(row.commission_allocated),
        };
      }),
      gmvShare: maybeNum(top3.gmv_share),
      revenueShare: maybeNum(top3.revenue_share),
      restGmvShare: maybeNum(top3.rest_gmv_share),
      restRevenueShare: maybeNum(top3.rest_revenue_share),
    },
  };
}

export function parseVendorMargin(json: unknown): VendorMargin {
  const root = record(json);
  return { ...vendorFigures(root), previous: previousOf(root, vendorFigures) };
}

function trendFigures(root: Record<string, unknown>): TrendFigures {
  const totals = record(root.totals);
  return {
    period: periodOf(root.period),
    byDay: list(root.by_day).map((row) => ({
      day: text(row.day),
      orders: num(row.orders),
      customers: num(row.customers),
      newCustomers: num(row.new_customers),
      repeatOrders: num(row.repeat_orders),
      aovPiasters: num(row.aov),
      aovWithFeePiasters: num(row.aov_with_fee),
      ordersPerActive: num(row.orders_per_active),
    })),
    totals: {
      orders: num(totals.orders),
      customers: num(totals.customers),
      newCustomers: num(totals.new),
      repeatOrders: num(totals.repeat),
      repeatRate30d: maybeNum(totals.repeat_rate_30d),
      repeatRate60d: maybeNum(totals.repeat_rate_60d),
      newOpen30d: num(totals.new_open_30d),
      aovPiasters: num(totals.aov),
      aovWithFeePiasters: num(totals.aov_with_fee),
      ordersPerActive: num(totals.orders_per_active),
    },
  };
}

export function parseCustomerTrend(json: unknown): CustomerTrend {
  const root = record(json);
  return { ...trendFigures(root), previous: previousOf(root, trendFigures) };
}

/** True when no delivered order touched a platform promo in this window. */
export function promoIsEmpty(effect: PromoEffect): boolean {
  return effect.promos.length === 0 && effect.total.uses === 0;
}

/** True when no vendor sold anything and no refusal was paid in this window. */
export function marginIsEmpty(margin: VendorMargin): boolean {
  return margin.vendors.length === 0;
}

/** True when the window has no delivered order at all. */
export function trendIsEmpty(trend: CustomerTrend): boolean {
  return trend.totals.orders === 0;
}
