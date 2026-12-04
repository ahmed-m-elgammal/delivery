// Vendor orders domain types. These are the slim shapes the live board needs:
// one card renders exactly these fields, nothing else travels (Supabase plan
// limits, Ali 52847765). The Supabase view behind them is documented in
// docs/dashboard-realtime.md.

export type OrderStatus = 'new' | 'preparing' | 'ready';

export interface OrderLine {
  nameAr: string;
  nameEn: string;
  quantity: number;
}

export interface RiderInfo {
  nameAr: string;
  nameEn: string;
  assignedAt: string;
  /** Null until the rider has a phone on file, and always in fixtures. */
  phone?: string | null;
}

export interface CustomerInfo {
  name: string | null;
  phone: string | null;
}

export interface VendorOrder {
  /**
   * The order part this card is. It is the identity of a card: one order can
   * have a part per vendor, and two parts of the same order share the order
   * code, so keys, lookups and actions all use this, never the code.
   */
  partId: string;
  /** Order code as the vendor reads it to support, e.g. "MK-1A2B3C". Display only. */
  number: string;
  status: OrderStatus;
  lines: OrderLine[];
  itemCount: number;
  totalPiasters: number;
  payment: 'cash_on_delivery';
  areaAr: string;
  areaEn: string;
  /** ISO timestamp of placement; countdowns derive from acceptDeadlineAt. */
  placedAt: string;
  /** ISO deadline for accepting. Null once the order is accepted or rejected. */
  acceptDeadlineAt: string | null;
  acceptedAt: string | null;
  prepMinutes: number | null;
  rider: RiderInfo | null;
  /** Who ordered. Absent in fixtures; the server sends it for real orders. */
  customer?: CustomerInfo | null;
}

export interface OrdersBoard {
  orders: VendorOrder[];
  todaySalesPiasters: number;
  /** Server time when the snapshot was produced; the client never polls for it. */
  serverTime: string;
}

export type ConnectionState = 'connecting' | 'live' | 'reconnecting';

export function isUnaccepted(order: VendorOrder): boolean {
  return order.status === 'new' && order.acceptDeadlineAt !== null;
}

export function sortNewestFirst(orders: VendorOrder[]): VendorOrder[] {
  return [...orders].sort((a, b) => Date.parse(b.placedAt) - Date.parse(a.placedAt));
}
