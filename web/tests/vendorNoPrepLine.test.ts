// The label side of the no-prep guard (0126). The button and the sentence have
// to agree: "waiting for a rider" is only true where a platform rider is
// actually coming. 0119 auto-accepts by product, not by fulfilment, so a
// no-prep pickup or own-rider part also sits at accepted, still holding the
// vendor's own ready step. There the line would sit next to a live button and
// promise a rider who was never dispatched.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { createElement } from 'react';
import './harness/register.mjs';

const { renderToStaticMarkup } = await import('react-dom/server');
const { LocaleProvider } = await import('@/i18n');
const { OrderCard } = await import(
  '@/features/orders/presentation/components/OrderCard'
);
const { cardActions } = await import('@/features/orders/domain/card-view');
const { nextVendorStep } = await import('@/features/orders/domain/order-card');

const NO_PREP_LINE = 'Nothing to prepare, waiting for a rider';
const MARK_READY = 'Order is ready';
const MARK_READY_FOR_PICKUP = 'Ready for pickup';

/** A part 0119 accepted at placement because nothing in it needs preparing. */
function acceptedNoPrep(over: Record<string, unknown> = {}) {
  return {
    partId: 'part-1',
    number: '1042',
    statusCode: 'accepted',
    status: 'preparing',
    fulfilment: 'delivery',
    deliveryMode: 'platform_riders',
    lines: [{ nameAr: 'شاورما', nameEn: 'Chicken shawarma', quantity: 2 }],
    itemCount: 2,
    totalPiasters: 8500,
    payment: 'cash_on_delivery',
    areaAr: 'شارع السلام',
    areaEn: 'El Salam St',
    placedAt: '2026-12-04T08:00:00Z',
    acceptDeadlineAt: null,
    acceptedAt: '2026-12-04T08:01:00Z',
    prepMinutes: null,
    rider: null,
    customer: { name: 'Mona Hassan', phone: '01000095001' },
    needsPreparation: false,
    ...over,
  };
}

function markup(order: Record<string, unknown>) {
  return renderToStaticMarkup(
    createElement(LocaleProvider, {
      initialLocale: 'en',
      children: createElement(OrderCard, {
        order,
        pending: false,
        prepDefaultMinutes: 15,
        urgentSeconds: 60,
        onAccept: () => {},
        onReject: () => {},
        onMarkReady: () => {},
        onAdvance: () => {},
        onCallRider: () => {},
      } as never),
    }),
  );
}

const kinds = (order: Record<string, unknown>) =>
  cardActions(order as never, nextVendorStep(order as never)).map((action) => action.kind);

test('a no-prep delivery with a platform rider says it is waiting for one', () => {
  const html = markup(acceptedNoPrep());
  assert.match(html, new RegExp(NO_PREP_LINE));
  // nothing to mark ready, because there is nothing to prepare; the one press
  // left is reject, which 0150 allows while no rider has the order
  assert.doesNotMatch(html, new RegExp(MARK_READY));
  assert.deepEqual(kinds(acceptedNoPrep()), ['reject']);
});

test('a no-prep pickup keeps its ready step and never says a rider is coming', () => {
  const pickup = acceptedNoPrep({ fulfilment: 'pickup', deliveryMode: null });
  const html = markup(pickup);
  assert.doesNotMatch(html, new RegExp(NO_PREP_LINE));
  assert.match(html, new RegExp(MARK_READY_FOR_PICKUP));
  assert.deepEqual(kinds(pickup), ['markReady', 'reject']);
});

test('a no-prep own-rider delivery keeps its ready step and no rider line', () => {
  const ownRider = acceptedNoPrep({ deliveryMode: 'own_riders' });
  const html = markup(ownRider);
  assert.doesNotMatch(html, new RegExp(NO_PREP_LINE));
  assert.match(html, new RegExp(MARK_READY));
  assert.deepEqual(kinds(ownRider), ['markReady', 'reject']);
});

test('a part that does need preparing keeps its step and no rider line', () => {
  const needsPrep = acceptedNoPrep({ needsPreparation: true });
  const html = markup(needsPrep);
  assert.doesNotMatch(html, new RegExp(NO_PREP_LINE));
  assert.match(html, new RegExp(MARK_READY));
  assert.deepEqual(kinds(needsPrep), ['markReady', 'reject']);
});
