// The plain-language layer for the growth cards: a takeaway sentence per
// section and a named best and worst, built from the same numbers the charts
// use. Pure functions so the wording rules can be tested without a browser.
import type { PromoEffect, VendorMargin, CustomerTrend } from '../domain/growth.ts';

export type Plain = { key: string; vars: Record<string, string | number> };

/** How the card turns a server number into words, in the current language. */
/** The nouns the trend sentence counts, each with four agreeing forms. */
export type TrendNoun = 'order' | 'customer' | 'customerNew';

export type PlainFormat = {
  money: (piasters: number) => string;
  rate: (value: number | null) => string;
  count: (value: number) => string;
  /** A count with its noun, agreeing at every plural branch. Without it the
   *  caller gets a bare count, which is what the wording tests want. */
  countNoun?: (value: number, noun: TrendNoun) => string;
};

export function promoLead(promo: PromoEffect, f: PlainFormat): Plain {
  const cost = f.money(promo.total.costPiasters);
  if (promo.total.repeatRate === null) {
    return { key: 'admin.plain.promo.leadNoRate', vars: { cost } };
  }
  return { key: 'admin.plain.promo.lead', vars: { cost, rate: f.rate(promo.total.repeatRate) } };
}

/** The promo that brought the most customers back, and the one that brought the fewest. */
export function promoNamed(promo: PromoEffect, f: PlainFormat): Plain | null {
  const rated = promo.promos.filter((row) => row.customers > 0 && row.repeatRate !== null);
  const sorted = [...rated].sort((a, b) => (b.repeatRate ?? 0) - (a.repeatRate ?? 0));
  const best = sorted[0];
  if (!best) return null;
  if (sorted.length === 1) {
    return { key: 'admin.plain.promo.one', vars: { code: best.code, rate: f.rate(best.repeatRate) } };
  }
  const worst = sorted[sorted.length - 1];
  if (!worst) return null;
  return {
    key: 'admin.plain.promo.bestWorst',
    vars: {
      best: best.code,
      bestRate: f.rate(best.repeatRate),
      worst: worst.code,
      worstRate: f.rate(worst.repeatRate),
    },
  };
}

export function marginLead(margin: VendorMargin, f: PlainFormat): Plain {
  const sales = margin.vendors.reduce((sum, row) => sum + row.gmvPiasters, 0);
  if (margin.top3.gmvShare === null) {
    return { key: 'admin.plain.margin.leadNoShare', vars: { sales: f.money(sales) } };
  }
  return { key: 'admin.plain.margin.lead', vars: { sales: f.money(sales), share: f.rate(margin.top3.gmvShare) } };
}

/** The biggest seller with what is kept from it, and the smallest seller. */
export function marginNamed(
  margin: VendorMargin,
  nameOf: (row: VendorMargin['vendors'][number]) => string,
  f: PlainFormat,
): Plain | null {
  const sorted = [...margin.vendors].sort((a, b) => b.gmvPiasters - a.gmvPiasters);
  const best = sorted[0];
  if (!best) return null;
  const head = {
    best: nameOf(best),
    bestSales: f.money(best.gmvPiasters),
    bestKeep: f.money(best.platformMarginPiasters),
  };
  const worst = sorted[sorted.length - 1];
  if (!worst || sorted.length === 1) return { key: 'admin.plain.margin.one', vars: head };
  return {
    key: 'admin.plain.margin.bestWorst',
    vars: { ...head, worst: nameOf(worst), worstSales: f.money(worst.gmvPiasters) },
  };
}

export function trendLead(trend: CustomerTrend, f: PlainFormat): Plain {
  const noun = f.countNoun ?? ((value: number) => f.count(value));
  return {
    key: 'admin.plain.trend.lead',
    vars: {
      orders: noun(trend.totals.orders, 'order'),
      customers: noun(trend.totals.customers, 'customer'),
      newOnes: noun(trend.totals.newCustomers, 'customerNew'),
    },
  };
}
