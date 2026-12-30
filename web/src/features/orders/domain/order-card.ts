// Maps the JSON the vendor_board / vendor_board_card / vendor_order_action
// functions return (migrations 0050, 0058) to the VendorOrder the board
// renders, and decides which button a card shows. Pure and dependency free so
// a node test can run it.
import type {
  DeliveryMode,
  Fulfilment,
  OrderLine,
  OrderStatus,
  OrdersBoard,
  RefusedPart,
  VendorOrder,
  VendorStep,
} from './types';

export interface RawCard {
  part_id: string;
  number: string;
  status: string;
  fulfilment?: string | null;
  delivery_mode?: string | null;
  total_piasters: number | string;
  placed_at: string;
  accept_deadline_at: string | null;
  /** orders.scheduled_for (0352): the slot the customer chose, null for now. */
  scheduled_for?: string | null;
  accepted_at: string | null;
  prep_minutes: number | null;
  needs_preparation?: boolean | null;
  area: string | null;
  /** The whole order's note (orders.note, 0232), null when the customer wrote none. */
  note?: string | null;
  customer_name: string | null;
  customer_phone: string | null;
  item_count: number | string;
  lines:
    | {
        name_ar?: string | null;
        name_en?: string | null;
        quantity: number;
        note?: string | null;
        /** order_items.ordered_grams (0369), sent from 0381. */
        ordered_grams?: number | string | null;
      }[]
    | null;
  rider: { name: string | null; phone: string | null; assigned_at: string } | null;
}

export interface RawRefused {
  part_id: string;
  number: string;
  reason: string;
  at: string;
  food_piasters: number | string;
  payer_food?: string | null;
  vendor_paid?: boolean | null;
  item_count?: number | string | null;
  customer_name?: string | null;
}

export interface RawBoard {
  orders: RawCard[];
  refused?: RawRefused[] | null;
  today_sales_piasters: number | string;
  is_busy?: boolean | null;
  busy_until?: string | null;
  server_time: string;
}

/** Steps after accepted and before the rider takes it all read as "preparing". */
export function boardStatus(code: string): OrderStatus {
  if (code === 'placed') return 'new';
  if (code === 'ready' || code === 'ready_for_pickup') return 'ready';
  if (code === 'picked_up' || code === 'on_the_way') return 'out';
  return 'preparing';
}

/** True while the part still belongs on the live board (0058 widened this). */
export function isOnBoard(code: string): boolean {
  return [
    'placed',
    'accepted',
    'preparing',
    'ready',
    'ready_for_pickup',
    'picked_up',
    'on_the_way',
  ].includes(code);
}

/**
 * The one step the vendor can take on this card right now, or null when the
 * next move is someone else's (a platform rider collecting, the customer
 * arriving for an order that is not ready yet).
 */
export function nextVendorStep(order: {
  statusCode: string;
  fulfilment: Fulfilment;
  deliveryMode: DeliveryMode | null;
}): VendorStep | null {
  if (order.fulfilment === 'pickup') {
    return order.statusCode === 'ready_for_pickup' ? 'collected' : null;
  }
  if (order.deliveryMode !== 'own_riders') return null;
  if (order.statusCode === 'ready') return 'picked_up';
  if (order.statusCode === 'picked_up') return 'on_the_way';
  if (order.statusCode === 'on_the_way') return 'delivered';
  return null;
}

const text = (value: string | null | undefined): string => value?.trim() ?? '';

/**
 * A grams count from the payload: a positive whole number, or null.
 *
 * A card from a server before 0381 sends no field, a line sold by the piece
 * sends null, and a zero is not a weight anyone packed - all three read null,
 * so the card draws no amount rather than "0 g".
 */
const grams = (value: number | string | null | undefined): number | null => {
  const number = typeof value === 'string' ? Number(value) : value;
  if (typeof number !== 'number' || !Number.isFinite(number)) return null;
  const whole = Math.round(number);
  return whole > 0 ? whole : null;
};

/**
 * What one of a line weighs, which is the number the card prints.
 *
 * `ordered_grams` is the amount TIMES the quantity (0369 writes w.grams *
 * l.qty), so a line of two 500 g bags carries 1000. The card already starts
 * that line with the count, so printing the total would read as two of them at
 * that weight - "2× Vine tomatoes / 1 kg" puts two kilos in the bag - and the
 * customer's own cart shows the per-unit amount beside the same "2×".
 *
 * The division is exact by construction: both sides are integers and the total
 * was multiplied from the unit, so nothing is rounded. A stored total that does
 * not divide by the count can only come from a hand-written row, and it reads
 * as no amount rather than as a number that is not what one of them weighs.
 */
export function perUnitGrams(line: Pick<OrderLine, 'orderedGrams' | 'quantity'>): number | null {
  const total = line.orderedGrams ?? null;
  if (total === null || line.quantity <= 0) return null;
  return total % line.quantity === 0 ? total / line.quantity : null;
}

export function parseCard(raw: RawCard): VendorOrder {
  const lines: OrderLine[] = (raw.lines ?? []).map((line) => {
    const ar = text(line.name_ar);
    const en = text(line.name_en);
    return {
      nameAr: ar || en,
      nameEn: en || ar,
      quantity: line.quantity,
      note: text(line.note) || null,
      orderedGrams: grams(line.ordered_grams),
    };
  });
  const area = text(raw.area);
  const riderName = raw.rider ? text(raw.rider.name) : '';
  const fulfilment: Fulfilment = raw.fulfilment === 'pickup' ? 'pickup' : 'delivery';
  const mode = raw.delivery_mode;
  const deliveryMode: DeliveryMode | null =
    mode === 'own_riders' || mode === 'platform_riders' ? mode : null;
  return {
    partId: raw.part_id,
    number: raw.number,
    statusCode: raw.status,
    status: boardStatus(raw.status),
    fulfilment,
    deliveryMode,
    lines,
    itemCount: Number(raw.item_count),
    totalPiasters: Number(raw.total_piasters),
    payment: 'cash_on_delivery',
    areaAr: area,
    areaEn: area,
    note: text(raw.note) || null,
    placedAt: raw.placed_at,
    acceptDeadlineAt: raw.accept_deadline_at,
    scheduledFor: raw.scheduled_for ?? null,
    acceptedAt: raw.accepted_at,
    prepMinutes: raw.prep_minutes,
    needsPreparation: raw.needs_preparation !== false,
    rider: raw.rider
      ? { nameAr: riderName, nameEn: riderName, assignedAt: raw.rider.assigned_at, phone: text(raw.rider.phone) || null }
      : null,
    customer: { name: text(raw.customer_name) || null, phone: text(raw.customer_phone) || null },
  };
}

export function parseRefused(raw: RawRefused): RefusedPart {
  return {
    partId: raw.part_id,
    number: raw.number,
    reasonCode: raw.reason,
    at: raw.at,
    foodPiasters: Number(raw.food_piasters ?? 0),
    payerFood: raw.payer_food ?? null,
    vendorPaid: raw.vendor_paid === true,
    itemCount: Number(raw.item_count ?? 0),
    customerName: raw.customer_name ?? '',
  };
}

export function parseBoard(raw: RawBoard): OrdersBoard {
  return {
    orders: raw.orders.map(parseCard),
    refused: (raw.refused ?? []).map(parseRefused),
    todaySalesPiasters: Number(raw.today_sales_piasters),
    isBusy: raw.is_busy === true,
    busyUntil: raw.busy_until ?? null,
    serverTime: raw.server_time,
  };
}
