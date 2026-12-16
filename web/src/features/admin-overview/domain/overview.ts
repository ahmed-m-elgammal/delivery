// Admin overview numbers.
//
// What the admin reads here follows rules-v1: the platform's income is the
// commission, a share of the delivery fee (section 3). Pickup orders and
// own-rider vendors write no ledger entry, so they add no fee and no income.
// Vendors are owed their food only. All amounts are integer piasters; the
// commission rounds to the nearest piaster, half up, once per order.
//
// The Supabase version returns these same aggregates from one server-side
// query (one row per day), never the order rows (docs/dashboard-realtime.md).

export type OverviewOrderStatus = 'open' | 'delivered' | 'cancelled' | 'refused';

/** The few columns the daily numbers need from one order. */
export interface OverviewOrder {
  id: string;
  /** ISO day the order was placed. */
  day: string;
  status: OverviewOrderStatus;
  fulfilment: 'delivery' | 'pickup';
  deliveryMode: 'platform_riders' | 'own_riders';
  itemsPiasters: number;
  deliveryFeePiasters: number;
  /** Vendor-funded discount on the order's parts (0028: vendor_food_due). */
  vendorDiscountPiasters?: number;
  /** Platform-funded promo on the order: parts' promo_discount plus delivery. */
  promoCostPiasters?: number;
}

export interface DayFigures {
  day: string;
  placed: number;
  open: number;
  delivered: number;
  /** Cancelled or refused. */
  lost: number;
  /** Food total of delivered orders. */
  salesPiasters: number;
  /** Delivery fees of delivered orders that platform riders carried. */
  feesPiasters: number;
  /** The commission Marketak keeps from those fees. */
  incomePiasters: number;
  /** Discounts the vendors funded, which come off what they are owed. */
  vendorDiscountPiasters: number;
  /** Platform-funded promo cost, which comes off the platform's take. */
  promoCostPiasters: number;
}

export interface AdminOverview {
  today: DayFigures;
  /** Newest day first, today included. */
  recentDays: DayFigures[];
  /** The commission percent the income was figured with (a setting). */
  commissionPct: number;
}

/** Half up on whole piasters. */
export function commissionOf(feePiasters: number, commissionPct: number): number {
  return Math.round((feePiasters * commissionPct) / 100);
}

const earnsPlatformFee = (order: OverviewOrder) =>
  order.status === 'delivered' &&
  order.fulfilment === 'delivery' &&
  order.deliveryMode === 'platform_riders';

export function summarizeDay(
  orders: OverviewOrder[],
  day: string,
  commissionPct: number,
): DayFigures {
  const ofDay = orders.filter((order) => order.day === day);
  const delivered = ofDay.filter((order) => order.status === 'delivered');
  const feeOrders = ofDay.filter(earnsPlatformFee);
  return {
    day,
    placed: ofDay.length,
    open: ofDay.filter((order) => order.status === 'open').length,
    delivered: delivered.length,
    lost: ofDay.filter((order) => order.status === 'cancelled' || order.status === 'refused').length,
    salesPiasters: delivered.reduce((sum, order) => sum + order.itemsPiasters, 0),
    feesPiasters: feeOrders.reduce((sum, order) => sum + order.deliveryFeePiasters, 0),
    incomePiasters: feeOrders.reduce(
      (sum, order) => sum + commissionOf(order.deliveryFeePiasters, commissionPct),
      0,
    ),
    vendorDiscountPiasters: delivered.reduce(
      (sum, order) => sum + (order.vendorDiscountPiasters ?? 0),
      0,
    ),
    promoCostPiasters: delivered.reduce((sum, order) => sum + (order.promoCostPiasters ?? 0), 0),
  };
}

/** `count` days ending at `today`, newest first. */
export function recentDayKeys(today: string, count: number): string[] {
  const [year, month, day] = today.split('-').map(Number);
  const start = Date.UTC(year ?? 1970, (month ?? 1) - 1, day ?? 1);
  return Array.from({ length: count }, (_, index) =>
    new Date(start - index * 86_400_000).toISOString().slice(0, 10),
  );
}

export function buildOverview(
  orders: OverviewOrder[],
  today: string,
  commissionPct: number,
  days: number,
): AdminOverview {
  const recentDays = recentDayKeys(today, days).map((day) => summarizeDay(orders, day, commissionPct));
  const [todayFigures] = recentDays;
  return {
    today: todayFigures ?? summarizeDay(orders, today, commissionPct),
    recentDays,
    commissionPct,
  };
}
