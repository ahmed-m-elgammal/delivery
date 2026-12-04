// Demo figures for a build with no Supabase. The shapes match 0068 exactly, so
// the screen lays out the same numbers it will read from the database.
import type {
  CashPosition,
  KpiPeriod,
  Revenue,
  RiderEconomics,
} from '../domain/analytics.ts';
import type { AnalyticsRepository } from './analytics-repository.ts';

const HOURS = 3_600_000;
const now = Date.now();
const ago = (hours: number) => new Date(now - hours * HOURS).toISOString();

const CASH: CashPosition = {
  asOf: new Date(now).toISOString(),
  riders: [
    { riderId: 'r1', name: 'Tarek', phone: '+201000000011', balancePiasters: 41_250, oldestAt: ago(52), ageHours: 52, openParts: 1 },
    { riderId: 'r2', name: 'Hany', phone: '+201000000012', balancePiasters: 18_900, oldestAt: ago(9), ageHours: 9, openParts: 0 },
    { riderId: 'r3', name: 'Mostafa', phone: '+201000000013', balancePiasters: 6_300, oldestAt: ago(2), ageHours: 2, openParts: 2 },
  ],
  vendors: [
    { vendorId: 'v1', nameAr: 'أبو طارق', nameEn: 'Abu Tarek', balancePiasters: 92_400, oldestAt: ago(70), ageHours: 70 },
    { vendorId: 'v2', nameAr: 'ماركت السلام', nameEn: 'El Salam Market', balancePiasters: 31_800, oldestAt: ago(30), ageHours: 30 },
  ],
  customers: { debtPiasters: 7_500, count: 2, oldestAt: ago(96) },
  totals: { riderCashPiasters: 66_450, vendorOwedPiasters: 124_200, customerDebtPiasters: 7_500 },
  atRisk: {
    ageHours: 24,
    riderCashPiasters: 41_250,
    customerDebtPiasters: 7_500,
    totalPiasters: 48_750,
    vendorOwedMemoPiasters: 124_200,
  },
};

const BY_DAY: Record<KpiPeriod, { day: string; commission: number; promo: number }[]> = {
  today: [{ day: new Date(now).toISOString().slice(0, 10), commission: 12_300, promo: -2_000 }],
  '7d': [
    { day: new Date(now).toISOString().slice(0, 10), commission: 12_300, promo: -2_000 },
    { day: new Date(now - 24 * HOURS).toISOString().slice(0, 10), commission: 15_600, promo: -1_500 },
    { day: new Date(now - 48 * HOURS).toISOString().slice(0, 10), commission: 9_800, promo: 0 },
  ],
  '30d': [
    { day: new Date(now).toISOString().slice(0, 10), commission: 12_300, promo: -2_000 },
    { day: new Date(now - 24 * HOURS).toISOString().slice(0, 10), commission: 15_600, promo: -1_500 },
    { day: new Date(now - 48 * HOURS).toISOString().slice(0, 10), commission: 9_800, promo: 0 },
    { day: new Date(now - 72 * HOURS).toISOString().slice(0, 10), commission: 11_050, promo: -800 },
  ],
};

const TOTALS: Record<KpiPeriod, { commission: number; promo: number; earnings: number; fees: number; refusal: number; own: number; held: number }> = {
  today: { commission: 12_300, promo: -2_000, earnings: 28_700, fees: 41_000, refusal: 1_200, own: 3_400, held: 1 },
  '7d': { commission: 37_700, promo: -3_500, earnings: 86_100, fees: 123_800, refusal: 4_100, own: 9_800, held: 2 },
  '30d': { commission: 151_200, promo: -12_400, earnings: 344_600, fees: 495_800, refusal: 15_300, own: 41_200, held: 4 },
};

function revenue(period: KpiPeriod): Revenue {
  const totals = TOTALS[period];
  return {
    period,
    fromAt: ago(period === 'today' ? 12 : period === '7d' ? 24 * 7 : 24 * 30),
    toAt: new Date(now).toISOString(),
    commissionPiasters: totals.commission,
    promoCostPiasters: totals.promo,
    netPiasters: totals.commission + totals.promo,
    deliveryFeesPiasters: totals.fees,
    riderEarningsPiasters: totals.earnings,
    refusalCommissionPiasters: totals.refusal,
    ownRiderFeesUnrecordedPiasters: totals.own,
    held: totals.held,
    byDay: BY_DAY[period].map((row) => ({
      day: row.day,
      commissionPiasters: row.commission,
      promoCostPiasters: row.promo,
      netPiasters: row.commission + row.promo,
    })),
    // the window before this one, as the RPC's previous block returns it
    previous: {
      period,
      fromAt: ago(period === 'today' ? 36 : period === '7d' ? 24 * 14 : 24 * 60),
      toAt: ago(period === 'today' ? 12 : period === '7d' ? 24 * 7 : 24 * 30),
      commissionPiasters: Math.round(totals.commission * 0.88),
      promoCostPiasters: Math.round(totals.promo * 1.1),
      netPiasters: Math.round(totals.commission * 0.88) + Math.round(totals.promo * 1.1),
      deliveryFeesPiasters: Math.round(totals.fees * 0.88),
      riderEarningsPiasters: Math.round(totals.earnings * 0.88),
      refusalCommissionPiasters: Math.round(totals.refusal * 0.9),
      ownRiderFeesUnrecordedPiasters: Math.round(totals.own * 0.9),
      held: 0,
      byDay: [],
    },
  };
}

const ECONOMICS: RiderEconomics['riders'] = [
  { riderId: 'r1', name: 'Tarek', deliveries: 34, feeOrders: 33, feesCollectedPiasters: 118_800, earningsPiasters: 89_100, commissionPiasters: 29_700, avgFeePiasters: 3_600, avgEarningPiasters: 2_700, cashHeldPiasters: 41_250 },
  { riderId: 'r2', name: 'Hany', deliveries: 21, feeOrders: 21, feesCollectedPiasters: 75_600, earningsPiasters: 56_700, commissionPiasters: 18_900, avgFeePiasters: 3_600, avgEarningPiasters: 2_700, cashHeldPiasters: 18_900 },
  { riderId: 'r3', name: 'Mostafa', deliveries: 9, feeOrders: 9, feesCollectedPiasters: 32_400, earningsPiasters: 24_300, commissionPiasters: 8_100, avgFeePiasters: 3_600, avgEarningPiasters: 2_700, cashHeldPiasters: 6_300 },
];

export const adminAnalyticsRepository: AnalyticsRepository = {
  cashPosition: () => Promise.resolve(CASH),
  revenue: (period) => Promise.resolve(revenue(period)),
  riderEconomics: (period) => Promise.resolve({ period, riders: ECONOMICS }),
};
