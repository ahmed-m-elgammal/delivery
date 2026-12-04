// Demo figures for a build with no Supabase. The shapes match 0070 exactly, so
// the screen lays out the same numbers it will read from the database.
import type { KpiPeriod } from '../../admin-analytics/domain/analytics.ts';
import type { CustomerTrend, PromoEffect, VendorMargin } from '../domain/growth.ts';
import type { GrowthRepository } from './growth-repository.ts';

const HOURS = 3_600_000;
const now = Date.now();
const dayIso = (daysAgo: number) => new Date(now - daysAgo * 24 * HOURS).toISOString().slice(0, 10);

const SCALE: Record<KpiPeriod, number> = { today: 0.15, '7d': 1, '30d': 4 };

const PROMOS: PromoEffect['promos'] = [
  {
    promoId: 'p1',
    code: 'WELCOME20',
    uses: 68,
    costPiasters: 9_520,
    customers: 52,
    ordersAfter: 71,
    repeatCustomers: 31,
    repeatRate: 59.6,
    baselineRepeatRate: 41.2,
  },
  {
    promoId: 'p2',
    code: 'WEEKEND50',
    uses: 24,
    costPiasters: 6_000,
    customers: 11,
    ordersAfter: 4,
    repeatCustomers: 3,
    repeatRate: 27.3,
    baselineRepeatRate: 41.2,
  },
];

function promoEffect(period: KpiPeriod): PromoEffect {
  const scale = SCALE[period];
  const promos = PROMOS.map((row) => ({
    ...row,
    uses: Math.round(row.uses * scale),
    costPiasters: Math.round(row.costPiasters * scale),
    customers: Math.round(row.customers * scale),
  }));
  return {
    period,
    windowDays: 30,
    promos,
    total: {
      costPiasters: Math.round(15_520 * scale),
      uses: Math.round(92 * scale),
      customers: Math.round(63 * scale),
      repeatRate: 54.0,
      openWindowCustomers: Math.round(14 * scale),
      baselineCustomers: Math.round(120 * scale),
      baselineRepeatRate: 41.2,
    },
    // the window before this one, as the RPC's previous block returns it
    previous: {
      period,
      windowDays: 30,
      promos: PROMOS.map((row) => ({
        ...row,
        uses: Math.round(row.uses * 0.8 * scale),
        costPiasters: Math.round(row.costPiasters * 0.8 * scale),
        customers: Math.round(row.customers * 0.8 * scale),
        repeatRate: Math.round((row.repeatRate ?? 0) * 0.8 * 10) / 10,
      })),
      total: {
        costPiasters: Math.round(12_400 * scale),
        uses: Math.round(74 * scale),
        customers: Math.round(48 * scale),
        repeatRate: 47.5,
        openWindowCustomers: 0,
        baselineCustomers: Math.round(120 * scale),
        baselineRepeatRate: 41.2,
      },
    },
  };
}

const MARGIN_VENDORS: VendorMarginRowSeed[] = [
  { nameAr: 'أبو طارق', nameEn: 'Abu Tarek', gmv: 1_240_000, commission: 62_000, promo: 4_100, refusal: 1_800 },
  { nameAr: 'ماركت السلام', nameEn: 'El Salam Market', gmv: 760_000, commission: 38_000, promo: 2_600, refusal: 0 },
  { nameAr: 'سوبر النيل', nameEn: 'Nile Supermarket', gmv: 540_000, commission: 27_000, promo: 1_200, refusal: 900 },
  { nameAr: 'مخبز العيلة', nameEn: 'El Eila Bakery', gmv: 210_000, commission: 10_500, promo: 400, refusal: 0 },
];

type VendorMarginRowSeed = {
  nameAr: string;
  nameEn: string;
  gmv: number;
  commission: number;
  promo: number;
  refusal: number;
};

function vendorMargin(period: KpiPeriod): VendorMargin {
  const scale = SCALE[period];
  const vendors = MARGIN_VENDORS.map((seed, index) => {
    const gmv = Math.round(seed.gmv * scale);
    const commission = Math.round(seed.commission * scale);
    const promo = Math.round(seed.promo * scale);
    return {
      vendorId: `v${index + 1}`,
      nameAr: seed.nameAr,
      nameEn: seed.nameEn,
      gmvPiasters: gmv,
      vendorDiscountPiasters: Math.round(gmv * 0.04),
      promoDiscountPiasters: promo,
      payablePiasters: Math.round(gmv * 0.96),
      refusalFoodPaidPiasters: Math.round(seed.refusal * scale),
      commissionAllocatedPiasters: commission,
      platformMarginPiasters: commission - promo,
    };
  });
  return {
    period,
    vendors,
    top3: {
      vendors: vendors.slice(0, 3).map((v) => ({
        vendorId: v.vendorId,
        nameAr: v.nameAr,
        nameEn: v.nameEn,
        gmvPiasters: v.gmvPiasters,
        commissionPiasters: v.commissionAllocatedPiasters,
      })),
      gmvShare: 92.2,
      revenueShare: 92.2,
      restGmvShare: 7.8,
      restRevenueShare: 7.8,
    },
    previous: {
      period,
      vendors: vendors.map((row) => ({
        ...row,
        gmvPiasters: Math.round(row.gmvPiasters * 0.86),
        commissionAllocatedPiasters: Math.round(row.commissionAllocatedPiasters * 0.86),
        platformMarginPiasters: Math.round(row.platformMarginPiasters * 0.86),
        payablePiasters: Math.round(row.payablePiasters * 0.86),
      })),
      top3: {
        vendors: [],
        gmvShare: 90.1,
        revenueShare: 90.1,
        restGmvShare: 9.9,
        restRevenueShare: 9.9,
      },
    },
  };
}

function customerTrend(period: KpiPeriod): CustomerTrend {
  const scale = SCALE[period];
  // The real RPC returns one row per day of the window, so the demo does too:
  // 30 rows for 30 days, which is what the day-over-day comparison needs.
  const days = period === 'today' ? 1 : period === '7d' ? 7 : 30;
  const byDay = Array.from({ length: days }, (_, index) => {
    const wave = 18 + ((index * 7) % 11) + (index % 3) * 2;
    const orders = Math.max(4, wave);
    const customers = Math.max(1, Math.round(orders * 0.62) + (index % 4));
    const aov = 15_900 + ((index * 350) % 1_400);
    return {
      day: dayIso(index),
      orders,
      customers,
      newCustomers: Math.max(1, Math.round(customers * (index < 15 ? 0.24 : 0.33))),
      repeatOrders: orders - Math.max(1, Math.round(customers * (index < 15 ? 0.24 : 0.33))),
      aovPiasters: aov,
      aovWithFeePiasters: aov + 2_400,
      ordersPerActive: Math.round((orders / customers) * 100) / 100,
    };
  });
  const orders = byDay.reduce((sum, row) => sum + row.orders, 0);
  const customers = byDay.reduce((sum, row) => sum + row.customers, 0);
  const newCustomers = byDay.reduce((sum, row) => sum + row.newCustomers, 0);
  return {
    period,
    byDay,
    totals: {
      orders,
      customers,
      newCustomers,
      repeatOrders: orders - newCustomers,
      repeatRate30d: 38.6,
      repeatRate60d: 51.2,
      newOpen30d: Math.round(9 * scale),
      aovPiasters: 16_500,
      aovWithFeePiasters: 18_900,
      ordersPerActive: Math.round((orders / customers) * 100) / 100,
    },
    previous: {
      period,
      byDay: [],
      totals: {
        orders: Math.round(orders * 0.93),
        customers: Math.round(customers * 0.95),
        newCustomers: Math.round(newCustomers * 0.88),
        repeatOrders: orders - newCustomers,
        repeatRate30d: 35.2,
        repeatRate60d: 48.0,
        newOpen30d: 0,
        aovPiasters: 15_800,
        aovWithFeePiasters: 18_100,
        ordersPerActive: Math.round((orders / customers) * 100) / 100,
      },
    },
  };
}

export const adminGrowthRepository: GrowthRepository = {
  promoEffect: (period) => Promise.resolve(promoEffect(period)),
  vendorMargin: (period) => Promise.resolve(vendorMargin(period)),
  customerTrend: (period) => Promise.resolve(customerTrend(period)),
};
