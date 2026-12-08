// What a card shows and how loud it is. Pure and dependency free so a node
// test can hold the rules the board is judged on: one primary action per
// card, and one escalation (the countdown), not two.
import type { VendorOrder, VendorStep } from './types';

export type CardActionKind = 'accept' | 'reject' | 'markReady' | 'advance' | 'callRider';

export interface CardAction {
  kind: CardActionKind;
  /** 'primary' is the one crimson button on the card. */
  variant: 'primary' | 'secondary';
  /** Set on 'advance': the step the vendor takes next. */
  step?: VendorStep;
}

/**
 * A part the system accepted at placement because nothing in it needs
 * preparing (0119), on its way with a platform rider: the kitchen has nothing
 * to mark, and the bag may already be with the rider, so markReady would be a
 * step that cannot be taken, and the card should say what it is waiting for
 * instead.
 *
 * Only for a platform-rider delivery. 0119 auto-accepts by product, not by
 * fulfilment, so a no-prep pickup part also lands at accepted, and its only
 * way forward is the vendor's ready, ready_for_pickup, collected; an
 * own-rider part likewise needs ready before picked_up (0106), and the rider
 * app that could take it early is platform riders only. On those two shapes a
 * platform rider is never coming, so the label would sit next to a live step
 * and promise someone who is not there.
 *
 * One predicate for both the button and the label: the label is the sentence
 * that explains why there is no button, so the two must never disagree.
 */
export function waitsForRider(order: VendorOrder): boolean {
  return (
    order.statusCode === 'accepted' &&
    order.needsPreparation === false &&
    order.fulfilment === 'delivery' &&
    order.deliveryMode === 'platform_riders'
  );
}

/**
 * Whether the card offers reject. Ali, 8 Dec 2026: a vendor may reject a part
 * the system accepted for him (0119) up to the moment a rider is assigned to
 * the order. 0150 enforces that boundary on the server; this decides whether
 * the button is drawn, and the two must agree.
 *
 * A part the vendor is already cooking or has packed can still be rejected,
 * because the decision's boundary is the rider and not the kitchen. A pickup
 * part the customer is at the counter for cannot: there the person is already
 * there. An own-rider part has no assignment row to read, so picked_up is its
 * boundary, and that is not a status the card rejects from.
 */
export function canReject(order: VendorOrder): boolean {
  if (order.rider !== null) return false;
  // the same four steps 0150 allows, named the same way: past ready the bag is
  // with somebody, and ready_for_pickup means the customer is at the counter
  return ['placed', 'accepted', 'preparing', 'ready'].includes(order.statusCode);
}

/**
 * The buttons a card offers, in render order. Exactly one is primary: the
 * next thing the vendor has to do. Everything else is secondary, so a column
 * of cards does not read as a stack of crimson bars.
 */
export function cardActions(order: VendorOrder, step: VendorStep | null): CardAction[] {
  const reject: CardAction[] = canReject(order)
    ? [{ kind: 'reject', variant: 'secondary' }]
    : [];
  if (order.status === 'new') {
    return [{ kind: 'accept', variant: 'primary' }, ...reject];
  }
  // nothing to press on a part that is only waiting for its rider (see
  // waitsForRider), beyond the reject the decision allows while nobody has it;
  // on a pickup or own-rider part the vendor's ready is still the only way
  // forward, and removing it would strand the order at accepted
  if (waitsForRider(order)) {
    return reject;
  }
  if (order.status === 'preparing') {
    return [{ kind: 'markReady', variant: 'primary' }, ...reject];
  }
  if (step !== null) {
    return [{ kind: 'advance', variant: 'primary', step }, ...reject];
  }
  // the next move is someone else's: a rider to call, or the customer
  if (order.status === 'ready' && order.fulfilment !== 'pickup') {
    return [{ kind: 'callRider', variant: 'secondary' }, ...reject];
  }
  return reject;
}

export type CountdownTone = 'neutral' | 'critical';

/**
 * The countdown starts neutral and only turns critical inside the alert
 * window's urgent point, so a card that has just arrived is not shouting.
 */
export function countdownTone(secondsLeft: number | null, urgentSeconds: number): CountdownTone {
  if (secondsLeft === null) return 'neutral';
  return secondsLeft <= urgentSeconds ? 'critical' : 'neutral';
}

/**
 * How many minutes a cooking part is past the prep time it was given, or null
 * while it is still inside it. A new order shouts because nobody has accepted
 * it; a cooking one had no way to shout at all, so a part could sit for two
 * hours and look healthy. The clock starts at acceptance, not at placement,
 * and falls back to the branch's default prep time.
 */
export function prepOverdueMinutes(
  order: {
    status: string;
    acceptedAt: string | null;
    prepMinutes: number | null;
    needsPreparation?: boolean;
  },
  nowMs: number,
  prepDefaultMinutes: number,
): number | null {
  if (order.status !== 'preparing') return null;
  // nothing to prepare means nothing can be overdue: the clock would run
  // against a vendor who was never asked to cook anything
  if (order.needsPreparation === false) return null;
  const acceptedMs = order.acceptedAt ? Date.parse(order.acceptedAt) : Number.NaN;
  if (Number.isNaN(acceptedMs)) return null;
  const minutes = order.prepMinutes ?? prepDefaultMinutes;
  if (!Number.isFinite(minutes) || minutes <= 0) return null;
  const over = Math.floor((nowMs - acceptedMs) / 60_000) - minutes;
  return over > 0 ? over : null;
}
