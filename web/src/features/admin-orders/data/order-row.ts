// Reads what the admin_* functions (migration 0053) return into the shapes the
// screens use. The server answers with jsonb, so every field is checked here
// once and a row that cannot be read is dropped, never half drawn.
import type { ActionFailure, AdminRider } from '../domain/order-actions.ts';
import type {
  AdminOrderRow,
  OrderItemPreview,
  OrderPerson,
  OrderStatusStep,
  StatusTone,
} from '../domain/orders.ts';

type Json = Record<string, unknown>;

const isJson = (value: unknown): value is Json =>
  typeof value === 'object' && value !== null && !Array.isArray(value);
const text = (value: unknown): string => (typeof value === 'string' ? value : '');
/** A field that means "nothing written" when it is blank, so the screen has one absence to check. */
const note = (value: unknown): string | null => text(value).trim() || null;
const count = (value: unknown): number => {
  const parsed = typeof value === 'number' ? value : Number(value);
  return Number.isFinite(parsed) ? parsed : 0;
};
const strings = (value: unknown): string[] =>
  Array.isArray(value) ? value.map((entry) => text(entry)) : [];

function person(value: unknown): OrderPerson | null {
  return isJson(value) ? { name: text(value.name), phone: text(value.phone) } : null;
}

function preview(value: unknown): OrderItemPreview[] {
  if (!Array.isArray(value)) return [];
  return value.filter(isJson).map((line) => ({
    nameAr: text(line.nameAr),
    nameEn: text(line.nameEn),
    quantity: count(line.quantity),
    note: note(line.note),
  }));
}

function location(value: unknown): AdminOrderRow['location'] {
  if (!isJson(value)) return null;
  const lat = Number(value.lat);
  const lon = Number(value.lon);
  return Number.isFinite(lat) && Number.isFinite(lon) ? { lat, lon } : null;
}

export function parseOrderRow(value: unknown): AdminOrderRow | null {
  if (!isJson(value) || !text(value.id) || !text(value.placedAt)) return null;
  return {
    id: text(value.id),
    code: text(value.code),
    placedAt: text(value.placedAt),
    statusCode: text(value.statusCode) || 'placed',
    waitingForRider: typeof value.waitingForRider === 'boolean' ? value.waitingForRider : undefined,
    anyBagPickedUp: typeof value.anyBagPickedUp === 'boolean' ? value.anyBagPickedUp : undefined,
    cancelReason: text(value.cancelReason),
    note: note(value.note),
    vendorNamesAr: strings(value.vendorNamesAr),
    vendorNamesEn: strings(value.vendorNamesEn),
    fulfilment: value.fulfilment === 'pickup' ? 'pickup' : 'delivery',
    deliveryMode: value.deliveryMode === 'own_riders' ? 'own_riders' : 'platform_riders',
    totalPiasters: count(value.totalPiasters),
    discountPiasters: count(value.discountPiasters),
    promoCode: text(value.promoCode),
    paymentMethod: 'cash',
    itemCount: count(value.itemCount),
    itemPreview: preview(value.itemPreview),
    customer: person(value.customer) ?? { name: '', phone: '' },
    addressLine: text(value.addressLine),
    location: location(value.location),
    rider: person(value.rider),
    needsConfirmationCall: value.needsConfirmationCall === true,
  };
}

export function parseOrderRows(value: unknown): AdminOrderRow[] {
  if (!Array.isArray(value)) return [];
  return value.map(parseOrderRow).filter((row): row is AdminOrderRow => row !== null);
}

export function parseRiders(value: unknown): AdminRider[] {
  if (!Array.isArray(value)) return [];
  return value.filter(isJson).map((rider) => ({
    id: text(rider.id),
    name: text(rider.name),
    phone: text(rider.phone),
    online: rider.online === true,
    activeOrders: count(rider.activeOrders),
  }));
}

/** 'accepted' reads 'admin.orders.step.accepted'; 'on_the_way' reads '...onTheWay'. */
export function stepLabelKey(code: string): string {
  const camel = code.replace(/_([a-z])/g, (_, letter: string) => letter.toUpperCase());
  return `admin.orders.step.${camel}`;
}

function toneOf(code: string, kind: string, terminal: boolean): StatusTone {
  if (kind === 'cancel' || kind === 'reject') return 'error';
  if (terminal) return 'success';
  return code === 'placed' ? 'warning' : 'primary';
}

export interface StatusStepRow {
  code: string;
  position: number;
  is_terminal: boolean;
  kind: string;
}

/**
 * The status_steps table holds one list per flow (delivery, own rider,
 * pickup). The screens need one list of codes: a code takes the earliest
 * position it has in any flow, and is final if any flow ends on it.
 *
 * These codes become the orders list's status filter, and that filter reads
 * `orders.derived_status`. derive_order_status (0026:12-34) only ever returns a
 * normal step or 'cancelled': a part's own terminal step collapses into
 * 'cancelled' there. So a part-level ending such as 'refused' (0212) or
 * 'rejected' is left out - offering it would be a chip that always finds
 * nothing, because no order ever carries that word.
 */
export function mergeSteps(rows: StatusStepRow[]): OrderStatusStep[] {
  const byCode = new Map<string, StatusStepRow>();
  for (const row of rows) {
    if (row.code !== 'cancelled' && (row.kind === 'cancel' || row.kind === 'reject')) continue;
    const seen = byCode.get(row.code);
    if (!seen) byCode.set(row.code, { ...row });
    else
      byCode.set(row.code, {
        ...seen,
        position: Math.min(seen.position, row.position),
        is_terminal: seen.is_terminal || row.is_terminal,
        kind: seen.kind === 'normal' ? row.kind : seen.kind,
      });
  }
  return [...byCode.values()]
    .sort((a, b) => a.position - b.position || (a.code < b.code ? -1 : 1))
    .map((row) => ({
      code: row.code,
      labelKey: stepLabelKey(row.code),
      tone: toneOf(row.code, row.kind, row.is_terminal),
      isFinal: row.is_terminal,
    }));
}

const FAILURES: Record<string, ActionFailure> = {
  not_admin: 'notAllowed',
  not_signed_in: 'notAllowed',
  not_assignable: 'notAllowed',
  already_final: 'alreadyFinal',
  // a hold two admins tried to release: the second is told it is released, not
  // that the order is closed - it is open and moving (0198, 0202)
  already_confirmed: 'alreadyReleased',
  already_picked_up: 'alreadyPickedUp',
  // 0242: a cancel cannot take a bag a rider is carrying
  past_pickup: 'pastPickup',
  rider_unavailable: 'riderUnavailable',
};

/** The server's 'admin_orders:<code>' message as the card's failure; never server text. */
export function failureOf(error: { message?: string; code?: string } | null): ActionFailure {
  const match = /admin_orders:([a-z_]+)/.exec(error?.message ?? '');
  const mapped = match ? FAILURES[match[1] ?? ''] : undefined;
  if (mapped) return mapped;
  return error?.code === '42501' ? 'notAllowed' : 'unavailable';
}
