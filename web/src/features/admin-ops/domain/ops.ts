// Admin operations: how long orders take, how vendors behave, what refusals
// cost. Every figure comes from the 0069 RPCs. Durations are minutes (one
// decimal) and shares are percentages; money is integer piasters.

/** The same three windows the 0069 RPCs take. */
export type KpiPeriod = 'today' | '7d' | '30d';
export const KPI_PERIODS: KpiPeriod[] = ['today', '7d', '30d'];
export const DEFAULT_PERIOD: KpiPeriod = '7d';

/** One timing row: the medians and p90s of each stage, and the late shares. */
export interface TimingRow {
  delivered: number;
  acceptMed: number | null;
  acceptP90: number | null;
  prepMed: number | null;
  prepP90: number | null;
  rideMed: number | null;
  rideP90: number | null;
  totalMed: number | null;
  totalP90: number | null;
  lateShare: number | null;
  acceptLateShare: number | null;
  vendorLateShare: number | null;
  riderLateShare: number | null;
}

export interface TimingDayRow extends TimingRow {
  day: string;
}

export interface TimingNamedRow extends TimingRow {
  id: string;
  name: string;
  nameAr: string;
  nameEn: string;
}

export interface OpsTiming {
  period: KpiPeriod;
  fromAt: string;
  toAt: string;
  days: number;
  /** The thresholds the late shares were figured with, from the settings. */
  lateAcceptMin: number;
  lateDeliveryMin: number;
  latePrepGraceMin: number;
  overall: TimingRow | null;
  byDay: TimingDayRow[];
  byVendor: TimingNamedRow[];
  byRider: TimingNamedRow[];
}

export interface VendorQualityRow {
  vendorId: string;
  nameAr: string;
  nameEn: string;
  parts: number;
  rejected: number;
  rejectRate: number | null;
  cancelledByAdmin: number;
  acceptMedMin: number | null;
  acceptP90Min: number | null;
  overAlertShare: number | null;
  /** Null until item availability is recorded: the screen says "needs data", never zero. */
  soldOutLines: number | null;
}

export interface VendorQuality {
  period: KpiPeriod;
  vendorAlertMin: number;
  /** Orders on hold, left out of every figure. */
  held: number;
  vendors: VendorQualityRow[];
}

export type RefusalGroup = 'customer' | 'rider';
export const REFUSAL_GROUPS: RefusalGroup[] = ['customer', 'rider'];

export interface RefusalCostRow {
  key: string;
  name: string;
  count: number;
  feeDebtPiasters: number;
  foodDebtPiasters: number;
  oldestAt: string | null;
}

export interface RefusalCost {
  period: KpiPeriod;
  group: RefusalGroup;
  total: {
    count: number;
    feeDebtPiasters: number;
    foodDebtPiasters: number;
    paidToVendorsPiasters: number;
  };
  rows: RefusalCostRow[];
}

export type OpsFailure = 'notAllowed' | 'badPeriod' | 'badGroup' | 'failed';

export class OpsError extends Error {
  readonly code: OpsFailure;
  constructor(code: OpsFailure) {
    super(`ops:${code}`);
    this.code = code;
  }
}

export function opsFailureFor(error: { code?: string; message?: string } | null): OpsFailure {
  if (!error) return 'failed';
  if (error.code === '42501') return 'notAllowed';
  const message = error.message ?? '';
  if (message.includes('admin_kpi:invalid_period')) return 'badPeriod';
  if (message.includes('admin_kpi:invalid_group')) return 'badGroup';
  if (message.includes('not_admin') || message.includes('not_signed_in')) return 'notAllowed';
  return 'failed';
}

function num(value: unknown): number {
  const parsed = typeof value === 'string' ? Number(value) : value;
  return typeof parsed === 'number' && Number.isFinite(parsed) ? parsed : 0;
}

/** A measure the server sends as null when its denominator is zero. */
function maybeNum(value: unknown): number | null {
  if (value === null || value === undefined) return null;
  const parsed = typeof value === 'string' ? Number(value) : value;
  return typeof parsed === 'number' && Number.isFinite(parsed) ? parsed : null;
}

function text(value: unknown): string {
  return typeof value === 'string' ? value : '';
}

function maybeText(value: unknown): string | null {
  return typeof value === 'string' && value !== '' ? value : null;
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

function timingRow(row: Record<string, unknown>): TimingRow {
  return {
    delivered: num(row.delivered),
    acceptMed: maybeNum(row.accept_med),
    acceptP90: maybeNum(row.accept_p90),
    prepMed: maybeNum(row.prep_med),
    prepP90: maybeNum(row.prep_p90),
    rideMed: maybeNum(row.ride_med),
    rideP90: maybeNum(row.ride_p90),
    totalMed: maybeNum(row.total_med),
    totalP90: maybeNum(row.total_p90),
    lateShare: maybeNum(row.late_share),
    acceptLateShare: maybeNum(row.accept_late_share),
    vendorLateShare: maybeNum(row.vendor_late_share),
    riderLateShare: maybeNum(row.rider_late_share),
  };
}

export function parseOpsTiming(json: unknown): OpsTiming {
  const root = record(json);
  return {
    period: (text(root.period) || '7d') as KpiPeriod,
    fromAt: text(root.from_at),
    toAt: text(root.to_at),
    days: num(root.days),
    lateAcceptMin: num(root.late_accept_min),
    lateDeliveryMin: num(root.late_delivery_min),
    latePrepGraceMin: num(root.late_prep_grace_min),
    overall: root.overall ? timingRow(record(root.overall)) : null,
    byDay: list(root.by_day).map((row) => ({ ...timingRow(row), day: text(row.day) })),
    byVendor: list(root.by_vendor).map((row) => {
      const name = nameOf(row.name);
      return { ...timingRow(row), id: text(row.vendor_id), name: name.en || name.ar, nameAr: name.ar, nameEn: name.en };
    }),
    byRider: list(root.by_rider).map((row) => {
      const name = text(row.name);
      return { ...timingRow(row), id: text(row.rider_id), name, nameAr: name, nameEn: name };
    }),
  };
}

export function parseVendorQuality(json: unknown): VendorQuality {
  const root = record(json);
  const vendors: VendorQualityRow[] = list(root.vendors).map((row) => {
    const name = nameOf(row.name);
    return {
      vendorId: text(row.vendor_id),
      nameAr: name.ar,
      nameEn: name.en,
      parts: num(row.parts),
      rejected: num(row.rejected),
      rejectRate: maybeNum(row.reject_rate),
      cancelledByAdmin: num(row.cancelled_by_admin),
      acceptMedMin: maybeNum(row.accept_med_min),
      acceptP90Min: maybeNum(row.accept_p90_min),
      overAlertShare: maybeNum(row.over_alert_share),
      soldOutLines: maybeNum(row.sold_out_lines),
    };
  });
  return {
    period: (text(root.period) || '7d') as KpiPeriod,
    vendorAlertMin: num(root.vendor_alert_min),
    held: num(root.held),
    vendors,
  };
}

export function parseRefusalCost(json: unknown): RefusalCost {
  const root = record(json);
  const total = record(root.total);
  return {
    period: (text(root.period) || '30d') as KpiPeriod,
    group: (text(root.group) === 'rider' ? 'rider' : 'customer') as RefusalGroup,
    total: {
      count: num(total.count),
      feeDebtPiasters: num(total.fee_debt),
      foodDebtPiasters: num(total.food_debt),
      paidToVendorsPiasters: num(total.paid_to_vendors),
    },
    rows: list(root.rows).map((row) => ({
      key: text(row.key),
      name: text(row.name) || text(row.key).slice(0, 8),
      count: num(row.count),
      feeDebtPiasters: num(row.fee_debt),
      foodDebtPiasters: num(row.food_debt),
      oldestAt: maybeText(row.oldest_at),
    })),
  };
}

/** Nothing was delivered in the window, so there is nothing to time. */
export function timingIsEmpty(timing: OpsTiming): boolean {
  return (timing.overall?.delivered ?? 0) === 0;
}
