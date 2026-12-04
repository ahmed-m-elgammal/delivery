// Vendor sales insights, read from vendor_sales_insights (migration 0071). The
// server counts on Cairo days and leaves out held parts. A part is "sold" unless
// it was rejected or cancelled; the reject and cancel rates are shares of
// everything that came in. Amounts are integer piasters.

export type InsightsPeriod = 'today' | '7d' | '30d';
export const INSIGHTS_PERIODS: InsightsPeriod[] = ['today', '7d', '30d'];

export interface TopItem {
  itemId: string;
  nameEn: string;
  nameAr: string;
  quantity: number;
  salesPiasters: number;
}

export interface Bucket {
  /** Cairo hour 0-23, or weekday 0 (Sunday) to 6. */
  index: number;
  orders: number;
  salesPiasters: number;
}

export interface Insights {
  received: number;
  orders: number;
  salesPiasters: number;
  avgBasketPiasters: number;
  rejected: number;
  cancelled: number;
  /** Percent with one decimal, null when no part came in. */
  rejectRate: number | null;
  cancelRate: number | null;
  topItems: TopItem[];
  /** Always 24 entries, hour 0 to 23, empty hours as zero. */
  byHour: Bucket[];
  /** Always 7 entries, Sunday first, empty days as zero. */
  byWeekday: Bucket[];
}

export interface InsightsBody {
  received?: number | string;
  orders?: number | string;
  sales?: number | string;
  avg_basket?: number | string;
  rejected?: number | string;
  cancelled?: number | string;
  reject_rate?: number | string | null;
  cancel_rate?: number | string | null;
  top_items?: Array<{
    item_id?: string;
    name?: { en?: string; ar?: string } | null;
    quantity?: number | string;
    sales?: number | string;
  }> | null;
  by_hour?: Array<{ hour?: number | string; orders?: number | string; sales?: number | string }> | null;
  by_weekday?: Array<{ dow?: number | string; orders?: number | string; sales?: number | string }> | null;
}

function num(value: unknown): number {
  const n = Number(value);
  return Number.isFinite(n) ? n : 0;
}

function rate(value: unknown): number | null {
  if (value === null || value === undefined) return null;
  const n = Number(value);
  return Number.isFinite(n) ? n : null;
}

function fill(
  rows: Array<Record<string, unknown>> | null | undefined,
  key: 'hour' | 'dow',
  size: number,
): Bucket[] {
  const buckets: Bucket[] = Array.from({ length: size }, (_, index) => ({ index, orders: 0, salesPiasters: 0 }));
  for (const row of rows ?? []) {
    const at = buckets[num(row[key])];
    if (!at) continue;
    at.orders = num(row.orders);
    at.salesPiasters = num(row.sales);
  }
  return buckets;
}

export function parseInsights(body: InsightsBody): Insights {
  return {
    received: num(body.received),
    orders: num(body.orders),
    salesPiasters: num(body.sales),
    avgBasketPiasters: num(body.avg_basket),
    rejected: num(body.rejected),
    cancelled: num(body.cancelled),
    rejectRate: rate(body.reject_rate),
    cancelRate: rate(body.cancel_rate),
    topItems: (body.top_items ?? []).map((row) => ({
      itemId: String(row.item_id ?? ''),
      nameEn: String(row.name?.en ?? ''),
      nameAr: String(row.name?.ar ?? ''),
      quantity: num(row.quantity),
      salesPiasters: num(row.sales),
    })),
    byHour: fill(body.by_hour as Array<Record<string, unknown>> | null, 'hour', 24),
    byWeekday: fill(body.by_weekday as Array<Record<string, unknown>> | null, 'dow', 7),
  };
}

/** The item name in the screen language, falling back to the other one. */
export function itemName(item: TopItem, locale: 'en' | 'ar'): string {
  const first = locale === 'ar' ? item.nameAr : item.nameEn;
  return first || item.nameEn || item.nameAr;
}

/** Bar height as a whole percent of the tallest bucket; a non-empty bucket never shows as nothing. */
export function barPercent(orders: number, max: number): number {
  if (orders <= 0 || max <= 0) return 0;
  return Math.max(4, Math.round((100 * orders) / max));
}
