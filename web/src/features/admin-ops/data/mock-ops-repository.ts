// Demo figures for a build with no Supabase. The shapes match 0069 exactly.
import type {
  KpiPeriod,
  OpsTiming,
  RefusalCost,
  RefusalGroup,
  TimingRow,
  VendorQuality,
} from '../domain/ops.ts';
import type { OpsRepository } from './ops-repository.ts';

const ROW: TimingRow = {
  delivered: 46,
  acceptMed: 1.8,
  acceptP90: 4.6,
  prepMed: 12.4,
  prepP90: 21.9,
  rideMed: 17.2,
  rideP90: 28.4,
  totalMed: 34.6,
  totalP90: 52.1,
  lateShare: 18.4,
  acceptLateShare: 6.2,
  vendorLateShare: 11.7,
  riderLateShare: 9.1,
};

const TODAY = new Date().toISOString().slice(0, 10);

function timing(period: KpiPeriod): OpsTiming {
  const days = period === 'today' ? 1 : period === '7d' ? 7 : 30;
  return {
    period,
    fromAt: new Date(Date.now() - days * 86_400_000).toISOString(),
    toAt: new Date().toISOString(),
    days,
    lateAcceptMin: 5,
    lateDeliveryMin: 20,
    latePrepGraceMin: 5,
    overall: { ...ROW, delivered: 46 * days },
    byDay: [
      { ...ROW, day: TODAY },
      { ...ROW, day: new Date(Date.now() - 86_400_000).toISOString().slice(0, 10), delivered: 39, totalMed: 36.2 },
      { ...ROW, day: new Date(Date.now() - 2 * 86_400_000).toISOString().slice(0, 10), delivered: 51, totalMed: 32.8 },
    ],
    byVendor: [
      { ...ROW, id: 'v1', name: 'Abu Tarek', nameAr: 'أبو طارق', nameEn: 'Abu Tarek', delivered: 28 },
      { ...ROW, id: 'v2', name: 'El Salam Market', nameAr: 'ماركت السلام', nameEn: 'El Salam Market', delivered: 11, prepMed: 8.2 },
    ],
    byRider: [
      { ...ROW, id: 'r1', name: 'Tarek', nameAr: 'Tarek', nameEn: 'Tarek', delivered: 19 },
      { ...ROW, id: 'r2', name: 'Hany', nameAr: 'Hany', nameEn: 'Hany', delivered: 15, rideMed: 19.8 },
    ],
  };
}

const QUALITY: VendorQuality = {
  period: '7d',
  vendorAlertMin: 2,
  held: 1,
  vendors: [
    { vendorId: 'v1', nameAr: 'أبو طارق', nameEn: 'Abu Tarek', parts: 34, rejected: 1, rejectRate: 2.9, cancelledByAdmin: 0, acceptMedMin: 1.6, acceptP90Min: 4.2, overAlertShare: 8.8, soldOutLines: null },
    { vendorId: 'v2', nameAr: 'ماركت السلام', nameEn: 'El Salam Market', parts: 21, rejected: 3, rejectRate: 14.3, cancelledByAdmin: 1, acceptMedMin: 3.4, acceptP90Min: 7.1, overAlertShare: 28.6, soldOutLines: null },
  ],
};

function refusalCost(period: KpiPeriod, group: RefusalGroup): RefusalCost {
  const rows = group === 'customer'
    ? [
        { key: 'c1', name: 'Mona', count: 2, feeDebtPiasters: 4_500, foodDebtPiasters: 12_000, oldestAt: new Date(Date.now() - 96 * 3_600_000).toISOString() },
        { key: 'c2', name: 'Hassan', count: 1, feeDebtPiasters: 3_000, foodDebtPiasters: 0, oldestAt: new Date(Date.now() - 20 * 3_600_000).toISOString() },
      ]
    : [
        { key: 'r1', name: 'Tarek', count: 2, feeDebtPiasters: 4_500, foodDebtPiasters: 12_000, oldestAt: new Date(Date.now() - 96 * 3_600_000).toISOString() },
        { key: 'r2', name: 'Hany', count: 1, feeDebtPiasters: 3_000, foodDebtPiasters: 0, oldestAt: new Date(Date.now() - 20 * 3_600_000).toISOString() },
      ];
  return {
    period,
    group,
    total: { count: 3, feeDebtPiasters: 7_500, foodDebtPiasters: 12_000, paidToVendorsPiasters: 12_000 },
    rows,
  };
}

export const adminOpsRepository: OpsRepository = {
  timing: (period) => Promise.resolve(timing(period)),
  vendorQuality: (period) => Promise.resolve({ ...QUALITY, period }),
  refusalCost: (period, group) => Promise.resolve(refusalCost(period, group)),
};
