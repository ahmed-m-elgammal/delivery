// Vendor orders domain types. These are the slim shapes the live board needs:
// one card renders exactly these fields, nothing else travels (Supabase plan
// limits, Ali 52847765). The Supabase view behind them is documented in
// docs/dashboard-realtime.md.

/**
 * The board columns. 'out' holds an own-rider part the vendor has picked up
 * and is delivering itself, so it stays visible until it is delivered.
 */
export type OrderStatus = 'new' | 'preparing' | 'ready' | 'out';

export type Fulfilment = 'delivery' | 'pickup';
export type DeliveryMode = 'platform_riders' | 'own_riders';

/** The steps the vendor itself can take from the board (0058). */
export type VendorStep = 'collected' | 'picked_up' | 'on_the_way' | 'delivered';

export interface OrderLine {
  nameAr: string;
  nameEn: string;
  quantity: number;
  /**
   * What the customer wrote about this line (order_items.note, 0006), read
   * through vendor_card_json. Null when they wrote nothing; absent from a
   * payload recorded before 0233.
   */
  note?: string | null;
  /**
   * How much of a weighed line the customer bought (order_items.ordered_grams,
   * 0369), read through vendor_card_json from 0381. It is the amount times the
   * quantity, so two 500 g bags are 1000 g. Null on a line sold by the piece,
   * and absent from a payload recorded before 0381: the card then draws no
   * amount rather than a zero, because a zero is a wrong weight, not a missing
   * one.
   */
  orderedGrams?: number | null;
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
  /** Order code as the vendor reads it to support, e.g. "MK-000123" (0134). Display only. */
  number: string;
  /** The step code the server holds, e.g. 'ready_for_pickup'. */
  statusCode: string;
  status: OrderStatus;
  fulfilment: Fulfilment;
  /** Null on a pickup part: nobody delivers it. */
  deliveryMode: DeliveryMode | null;
  lines: OrderLine[];
  /**
   * The customer's request for the whole order (orders.note, 0232), read
   * through vendor_card_json. Null when there is none; absent from a payload
   * recorded before 0233, which is why the card reads it as falsy.
   */
  note?: string | null;
  itemCount: number;
  totalPiasters: number;
  payment: 'cash_on_delivery';
  areaAr: string;
  areaEn: string;
  /** ISO timestamp of placement; countdowns derive from acceptDeadlineAt. */
  placedAt: string;
  /** ISO deadline for accepting. Null once the order is accepted or rejected. */
  acceptDeadlineAt: string | null;
  /** The slot a scheduled order is for (0352); null for an order for now. */
  scheduledFor: string | null;
  acceptedAt: string | null;
  prepMinutes: number | null;
  /**
   * Whether anything in this part needs the kitchen (0119, 0126). Absent in
   * fixtures and older payloads, and read as true: the safe side is that the
   * card offers the vendor's next step.
   */
  needsPreparation?: boolean;
  rider: RiderInfo | null;
  /** Who ordered. Absent in fixtures; the server sends it for real orders. */
  customer?: CustomerInfo | null;
}

/**
 * A part a customer refused today (0217): the reason CODE - never the admin's
 * free text, which can carry customer details - the food it was worth, and
 * whether the vendor was paid for it out of the refusal.
 */
export interface RefusedPart {
  partId: string;
  number: string;
  reasonCode: string;
  at: string;
  foodPiasters: number;
  payerFood: string | null;
  /** True when the food is paid for by someone other than the vendor. */
  vendorPaid: boolean;
  itemCount: number;
  customerName: string;
}

export interface OrdersBoard {
  orders: VendorOrder[];
  /** Today's refusals, newest first. Empty on a board with none. */
  refused: RefusedPart[];
  todaySalesPiasters: number;
  /** True while the vendor paused new orders (0057). */
  isBusy: boolean;
  /** When that pause ends; null when it lasts until the vendor resumes. */
  busyUntil: string | null;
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
