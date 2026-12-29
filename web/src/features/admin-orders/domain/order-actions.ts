// What an admin can do from an order card, and the rules that decide whether
// a button shows. The server has the last word on every write; these rules only
// keep the card from offering what can never work.
import type { AdminOrderRow, OrderItemPreview, OrderStatusStep } from './orders';
import type { OrderPart, RefusalReason, RefusalResult } from './refusal';

export interface AdminRider {
  id: string;
  name: string;
  phone: string;
  online: boolean;
  /** Orders this rider is carrying right now. */
  activeOrders: number;
}

/** The server caps a cancel reason at 200 characters (0036_cancel_order.sql:53, 0053:261). */
export const CANCEL_REASON_MAX = 200;

/** The server caps a release note at 200 characters too (0198). */
export const RELEASE_NOTE_MAX = 200;

export type NoteProblem = 'noteRequired' | 'noteTooLong';

/**
 * The release is recorded with a reason, so the note is required: a blank one
 * would leave the audit row saying who and when but never why, and the one case
 * that matters - a vendor called us, the customer changed something - is the
 * case worth having written down.
 */
export function releaseNoteProblem(note: string): NoteProblem | null {
  const trimmed = note.trim();
  if (trimmed === '') return 'noteRequired';
  if (trimmed.length > RELEASE_NOTE_MAX) return 'noteTooLong';
  return null;
}

export type ActionFailure =
  | 'notAllowed'
  | 'alreadyFinal'
  // a hold that another admin already released: the order is open and moving,
  // so it must not be told it is closed (0202)
  | 'alreadyReleased'
  | 'alreadyPickedUp'
  // 0242: the bag is in a rider's hands, so a cancel would write no money at
  // all - the rider's fee would not exist and the cash he holds would be off
  // the books. The refusal panel is the door for that state.
  | 'pastPickup'
  | 'riderUnavailable'
  | 'unavailable';

export type ActionResult = { ok: true; row: AdminOrderRow } | { ok: false; reason: ActionFailure };

/** The four writes the card can ask for, plus the rider list the picker needs. */
export interface OrderActions {
  listRiders: () => Promise<AdminRider[]>;
  assignRider: (orderId: string, riderId: string) => Promise<ActionResult>;
  /** The reason is optional: an empty one cancels just the same and shows no line. */
  cancelOrder: (orderId: string, reason?: string) => Promise<ActionResult>;
  /** Releases the confirmation-call hold, so the shop can see the order (0198). */
  confirmOrder: (orderId: string, note: string) => Promise<ActionResult>;
  listParts: (orderId: string) => Promise<OrderPart[]>;
  listRefusalReasons: () => Promise<RefusalReason[]>;
  /** The reason is a code from the policy; the admin's own words go in the note. */
  recordRefusal: (
    orderId: string,
    partId: string,
    reasonCode: string,
    note: string,
  ) => Promise<RefusalResult>;
}

const isFinal = (row: AdminOrderRow, steps: OrderStatusStep[]) =>
  steps.some((step) => step.code === row.statusCode && step.isFinal);

/**
 * The order's status is the earliest step among its open bags, so picked_up or
 * on_the_way means every open bag is already with its rider. The server skips
 * those bags (0137) and refuses with already_picked_up when none is left.
 */
const WITH_RIDER = new Set(['picked_up', 'on_the_way']);

/**
 * Only open delivery orders carried by Marketak riders, not yet picked up, take
 * a rider from the admin.
 *
 * `anyBagPickedUp` is the two-bag case the order's status cannot show: a bag in
 * a rider's hands beside a bag still on the counter derives to the earlier step,
 * so the row reads 'ready' and this used to offer a change the server would
 * half apply. One bag in a hand is now the whole order's answer (0374), so the
 * card stops offering it there too.
 */
export function canAssign(row: AdminOrderRow, steps: OrderStatusStep[]): boolean {
  return (
    row.fulfilment === 'delivery' &&
    row.deliveryMode === 'platform_riders' &&
    !isFinal(row, steps) &&
    !WITH_RIDER.has(row.statusCode) &&
    row.anyBagPickedUp !== true
  );
}

/**
 * A bag a rider has picked up cannot be cancelled, by anyone (0242). A cancel
 * ends the part with a status event and writes no ledger row, so the rider's fee
 * is never written and the customer's cash in his hand has no entry - the books
 * balance while the money is in his pocket. The server refuses it with
 * past_pickup, and the refusal panel is open on exactly these parts
 * ([canRefuse] uses the same set), which is the door that pays everyone.
 *
 * A bag at ready is still cancellable with a rider on it: no money has been
 * written, and the rider can hand it back himself (0155).
 */
export function canCancel(row: AdminOrderRow, steps: OrderStatusStep[]): boolean {
  return !isFinal(row, steps) && !WITH_RIDER.has(row.statusCode);
}

/**
 * A refusal is recorded where the rider is at the door with the food, which is
 * the server's window (0214:82-88): a delivery part at picked_up or on_the_way,
 * a pickup part at ready_for_pickup. Anything else answers wrong_step, and a
 * held order answers part_held - so the card offers neither.
 *
 * The row's status is the earliest step among its open bags, so a row reading
 * picked_up or on_the_way has a bag in that window, and a row past it has none.
 * The card never offers what the server will reject; a wider admin window is a
 * separate product decision, not this branch.
 */
export function canRefuse(row: AdminOrderRow, steps: OrderStatusStep[]): boolean {
  if (isFinal(row, steps) || row.needsConfirmationCall) return false;
  if (row.fulfilment === 'pickup') return row.statusCode === 'ready_for_pickup';
  return WITH_RIDER.has(row.statusCode);
}

/**
 * A flagged customer's order waits for a confirmation call, and every part of it
 * is held: the vendor board, the vendor's own reads and the stuck list all skip
 * a held part, so nothing can move until an admin releases it (0198). The card
 * offers that only while the hold is on.
 */
export const canConfirm = (row: AdminOrderRow): boolean => row.needsConfirmationCall;

export type RiderSlot = 'assigned' | 'unassigned' | 'ownRider' | 'pickup';

/** What the driver block says for this order. */
export function riderSlot(row: AdminOrderRow): RiderSlot {
  if (row.fulfilment === 'pickup') return 'pickup';
  if (row.rider) return 'assigned';
  return row.deliveryMode === 'own_riders' ? 'ownRider' : 'unassigned';
}

/** A tel: link target: digits and a leading plus only. */
export function telHref(phone: string): string {
  return `tel:${phone.replace(/[^\d+]/g, '')}`;
}

/** Directions to the dropped pin on the public map site. Needs no key. */
export function directionsUrl(location: { lat: number; lon: number }): string {
  return `https://www.google.com/maps/dir/?api=1&destination=${location.lat},${location.lon}`;
}

export function previewName(item: OrderItemPreview, locale: 'ar' | 'en'): string {
  return locale === 'ar' ? item.nameAr : item.nameEn;
}

/** How many items the preview leaves out. */
export function hiddenItemCount(row: AdminOrderRow): number {
  return Math.max(0, row.itemCount - row.itemPreview.reduce((sum, item) => sum + item.quantity, 0));
}
