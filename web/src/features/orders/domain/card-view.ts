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
 * The buttons a card offers, in render order. Exactly one is primary: the
 * next thing the vendor has to do. Everything else is secondary, so a column
 * of cards does not read as a stack of crimson bars.
 */
export function cardActions(order: VendorOrder, step: VendorStep | null): CardAction[] {
  if (order.status === 'new') {
    return [
      { kind: 'accept', variant: 'primary' },
      { kind: 'reject', variant: 'secondary' },
    ];
  }
  // A part the system accepted at placement because nothing in it needs
  // preparing (0119): the kitchen has nothing to mark, and the bag may already
  // be with a rider, so markReady would be a step that cannot be taken.
  //
  // Only for a platform-rider delivery. 0119 auto-accepts by product, not by
  // fulfilment, so a no-prep pickup part also lands at accepted, and its only
  // way forward is the vendor's ready, ready_for_pickup, collected; an
  // own-rider part likewise needs ready before picked_up (0106), and the rider
  // app that could take it early is platform riders only. Removing the button
  // there would strand the order at accepted for good.
  if (
    order.statusCode === 'accepted' &&
    order.needsPreparation === false &&
    order.fulfilment === 'delivery' &&
    order.deliveryMode === 'platform_riders'
  ) {
    return [];
  }
  if (order.status === 'preparing') {
    return [{ kind: 'markReady', variant: 'primary' }];
  }
  if (step !== null) {
    return [{ kind: 'advance', variant: 'primary', step }];
  }
  // the next move is someone else's: a rider to call, or the customer
  if (order.status === 'ready' && order.fulfilment !== 'pickup') {
    return [{ kind: 'callRider', variant: 'secondary' }];
  }
  return [];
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
