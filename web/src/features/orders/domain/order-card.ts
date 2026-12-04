// Maps the JSON the vendor_board / vendor_board_card / vendor_order_action
// functions return (migration 0050) to the VendorOrder the board renders.
// Pure and dependency free so a node test can run it.
import type { OrderLine, OrderStatus, OrdersBoard, VendorOrder } from './types';

export interface RawCard {
  part_id: string;
  number: string;
  status: string;
  total_piasters: number | string;
  placed_at: string;
  accept_deadline_at: string | null;
  accepted_at: string | null;
  prep_minutes: number | null;
  area: string | null;
  customer_name: string | null;
  customer_phone: string | null;
  item_count: number | string;
  lines: { name_ar?: string | null; name_en?: string | null; quantity: number }[] | null;
  rider: { name: string | null; phone: string | null; assigned_at: string } | null;
}

export interface RawBoard {
  orders: RawCard[];
  today_sales_piasters: number | string;
  server_time: string;
}

/** Steps after accepted and before the rider takes it all read as "preparing". */
export function boardStatus(code: string): OrderStatus {
  if (code === 'placed') return 'new';
  if (code === 'ready' || code === 'ready_for_pickup') return 'ready';
  return 'preparing';
}

/** True while the part still belongs on the live board. */
export function isOnBoard(code: string): boolean {
  return ['placed', 'accepted', 'preparing', 'ready', 'ready_for_pickup'].includes(code);
}

const text = (value: string | null | undefined): string => value?.trim() ?? '';

export function parseCard(raw: RawCard): VendorOrder {
  const lines: OrderLine[] = (raw.lines ?? []).map((line) => {
    const ar = text(line.name_ar);
    const en = text(line.name_en);
    return { nameAr: ar || en, nameEn: en || ar, quantity: line.quantity };
  });
  const area = text(raw.area);
  const riderName = raw.rider ? text(raw.rider.name) : '';
  return {
    partId: raw.part_id,
    number: raw.number,
    status: boardStatus(raw.status),
    lines,
    itemCount: Number(raw.item_count),
    totalPiasters: Number(raw.total_piasters),
    payment: 'cash_on_delivery',
    areaAr: area,
    areaEn: area,
    placedAt: raw.placed_at,
    acceptDeadlineAt: raw.accept_deadline_at,
    acceptedAt: raw.accepted_at,
    prepMinutes: raw.prep_minutes,
    rider: raw.rider
      ? { nameAr: riderName, nameEn: riderName, assignedAt: raw.rider.assigned_at, phone: text(raw.rider.phone) || null }
      : null,
    customer: { name: text(raw.customer_name) || null, phone: text(raw.customer_phone) || null },
  };
}

export function parseBoard(raw: RawBoard): OrdersBoard {
  return {
    orders: raw.orders.map(parseCard),
    todaySalesPiasters: Number(raw.today_sales_piasters),
    serverTime: raw.server_time,
  };
}
