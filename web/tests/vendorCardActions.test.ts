import assert from 'node:assert/strict';
import { test } from 'node:test';
import {
  cardActions,
  countdownTone,
  type CardAction,
} from '../src/features/orders/domain/card-view.ts';
import { nextVendorStep } from '../src/features/orders/domain/order-card.ts';
import type { VendorOrder } from '../src/features/orders/domain/types.ts';

function order(overrides: Partial<VendorOrder> = {}): VendorOrder {
  return {
    partId: 'part-1',
    number: '1042',
    statusCode: 'placed',
    status: 'new',
    fulfilment: 'delivery',
    deliveryMode: 'platform_riders',
    lines: [{ nameAr: 'شاورما', nameEn: 'Chicken shawarma', quantity: 2 }],
    itemCount: 2,
    totalPiasters: 8500,
    payment: 'cash_on_delivery',
    areaAr: 'شارع السلام',
    areaEn: 'El Salam St',
    placedAt: '2026-12-04T08:00:00Z',
    scheduledFor: null,
    acceptDeadlineAt: '2026-12-04T08:02:00Z',
    acceptedAt: null,
    prepMinutes: null,
    rider: null,
    ...overrides,
  };
}

const primaries = (actions: CardAction[]) => actions.filter((action) => action.variant === 'primary');

/** The card as the board builds it: the action list plus the step it derived. */
function actionsFor(value: VendorOrder): CardAction[] {
  return cardActions(value, nextVendorStep(value));
}

test('a new order has one primary, and reject is not a second one', () => {
  const actions = actionsFor(order());
  assert.equal(primaries(actions).length, 1);
  assert.equal(primaries(actions)[0].kind, 'accept');
  assert.deepEqual(
    actions.map((action) => action.kind),
    ['accept', 'reject'],
  );
  assert.equal(actions[1].variant, 'secondary');
});

test('a preparing order has one primary, and reject sits beside it', () => {
  // 0150, Ali 8 Dec: a part the vendor is cooking can still be rejected while
  // no rider has it, so the card offers it as the secondary it is.
  const actions = actionsFor(
    order({ status: 'preparing', statusCode: 'preparing', acceptDeadlineAt: null, acceptedAt: '2026-12-04T08:01:00Z' }),
  );
  assert.deepEqual(actions.map((action) => action.kind), ['markReady', 'reject']);
  assert.equal(actions[0].variant, 'primary');
  assert.equal(actions[1].variant, 'secondary');
  assert.equal(primaries(actions).length, 1);
});

test('an own-rider card advances with one primary and no rider call', () => {
  const actions = actionsFor(
    order({ status: 'ready', statusCode: 'ready', deliveryMode: 'own_riders', acceptDeadlineAt: null }),
  );
  assert.deepEqual(actions.map((action) => action.kind), ['advance', 'reject']);
  assert.equal(actions[0].kind, 'advance');
  assert.equal(actions[0].step, 'picked_up');
  assert.equal(primaries(actions).length, 1);
});

test('a ready card waiting on a platform rider has no primary at all', () => {
  const actions = actionsFor(
    order({ status: 'ready', statusCode: 'ready', deliveryMode: 'platform_riders', acceptDeadlineAt: null }),
  );
  assert.deepEqual(actions.map((action) => action.kind), ['callRider', 'reject']);
  assert.equal(primaries(actions).length, 0);
});

test('a pickup card that is already collected offers nothing', () => {
  const actions = actionsFor(
    order({
      status: 'ready',
      statusCode: 'collected',
      fulfilment: 'pickup',
      deliveryMode: null,
      acceptDeadlineAt: null,
    }),
  );
  assert.deepEqual(actions, []);
});

test('no card ever shows more than one primary', () => {
  const cards: VendorOrder[] = [
    order(),
    order({ status: 'preparing', statusCode: 'preparing', acceptDeadlineAt: null }),
    order({ status: 'ready', statusCode: 'ready', deliveryMode: 'own_riders', acceptDeadlineAt: null }),
    order({ status: 'out', statusCode: 'on_the_way', deliveryMode: 'own_riders', acceptDeadlineAt: null }),
    order({ status: 'ready', statusCode: 'ready_for_pickup', fulfilment: 'pickup', deliveryMode: null, acceptDeadlineAt: null }),
  ];
  for (const card of cards) {
    const count = primaries(actionsFor(card)).length;
    assert.ok(count <= 1, `${card.statusCode} showed ${count} primaries`);
  }
});

test('the countdown is neutral until the urgent point, then critical', () => {
  assert.equal(countdownTone(120, 60), 'neutral');
  assert.equal(countdownTone(61, 60), 'neutral');
  assert.equal(countdownTone(60, 60), 'critical');
  assert.equal(countdownTone(9, 60), 'critical');
  assert.equal(countdownTone(0, 60), 'critical');
});

test('a card with no deadline has no countdown tone to shout with', () => {
  assert.equal(countdownTone(null, 60), 'neutral');
});

test('a part with nothing to prepare offers no step, even at accepted', () => {
  // 0119 accepts it at placement and 0123 lets the rider collect it: markReady
  // would be a step with nothing to mark, and may already be too late.
  const accepted = order({
    statusCode: 'accepted',
    status: 'preparing',
    acceptDeadlineAt: null,
    acceptedAt: '2026-12-04T08:01:00Z',
    needsPreparation: false,
  });
  assert.deepEqual(actionsFor(accepted), [{ kind: 'reject', variant: 'secondary' }]);
  // the same card for a part that does need preparing keeps its button
  assert.deepEqual(actionsFor({ ...accepted, needsPreparation: true }), [
    { kind: 'markReady', variant: 'primary' },
    { kind: 'reject', variant: 'secondary' },
  ]);
});

test('a no-prep pickup or own-rider part keeps the vendor step it still needs', () => {
  // 0119 auto-accepts by product, not by fulfilment, so these two shapes also
  // land at accepted with nothing to prepare. Their only way forward is the
  // vendor's ready, so the no-prep guard must not take that button away.
  const pickup = order({
    statusCode: 'accepted',
    status: 'preparing',
    fulfilment: 'pickup',
    deliveryMode: null,
    acceptDeadlineAt: null,
    acceptedAt: '2026-12-04T08:01:00Z',
    needsPreparation: false,
  });
  assert.deepEqual(actionsFor(pickup), [
    { kind: 'markReady', variant: 'primary' },
    { kind: 'reject', variant: 'secondary' },
  ]);

  const ownRider = order({
    statusCode: 'accepted',
    status: 'preparing',
    deliveryMode: 'own_riders',
    acceptDeadlineAt: null,
    acceptedAt: '2026-12-04T08:01:00Z',
    needsPreparation: false,
  });
  assert.deepEqual(actionsFor(ownRider), [
    { kind: 'markReady', variant: 'primary' },
    { kind: 'reject', variant: 'secondary' },
  ]);
});

test('a rider on the order closes the reject button', () => {
  // 0150: the rider is the boundary. Once one is assigned the vendor cannot
  // reject, and the card must not offer what the server refuses.
  const rider = { nameAr: 'سيد', nameEn: 'Sayed', assignedAt: '2026-12-04T08:05:00Z', phone: '01000000003' };
  const preparing = order({
    status: 'preparing',
    statusCode: 'preparing',
    acceptDeadlineAt: null,
    acceptedAt: '2026-12-04T08:01:00Z',
    rider,
  });
  assert.deepEqual(actionsFor(preparing).map((action) => action.kind), ['markReady']);
  const ready = order({ status: 'ready', statusCode: 'ready', acceptDeadlineAt: null, rider });
  assert.deepEqual(actionsFor(ready).map((action) => action.kind), ['callRider']);
});

test('a pickup part the customer is collecting is not rejectable', () => {
  const actions = actionsFor(
    order({
      status: 'ready',
      statusCode: 'ready_for_pickup',
      fulfilment: 'pickup',
      deliveryMode: null,
      acceptDeadlineAt: null,
    }),
  );
  assert.deepEqual(actions.map((action) => action.kind), ['advance']);
  assert.equal(actions[0].step, 'collected');
});

test('a part already out with the rider is not rejectable', () => {
  const actions = actionsFor(
    order({ status: 'out', statusCode: 'on_the_way', deliveryMode: 'own_riders', acceptDeadlineAt: null }),
  );
  assert.deepEqual(actions.map((action) => action.kind), ['advance']);
});
