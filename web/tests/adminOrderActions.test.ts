import assert from 'node:assert/strict';
import { test } from 'node:test';
import {
  canAssign,
  canCancel,
  canConfirm,
  canRefuse,
  releaseNoteProblem,
  directionsUrl,
  hiddenItemCount,
  riderSlot,
  telHref,
} from '../src/features/admin-orders/domain/order-actions.ts';
import {
  splitElapsed,
  type AdminOrderRow,
  type OrderStatusStep,
} from '../src/features/admin-orders/domain/orders.ts';

const steps: OrderStatusStep[] = [
  { code: 'placed', labelKey: 'p', tone: 'warning', isFinal: false },
  { code: 'delivered', labelKey: 'd', tone: 'success', isFinal: true },
];

const row = (over: Partial<AdminOrderRow> = {}): AdminOrderRow => ({
  id: 'o',
  code: 'MK-1',
  placedAt: '2026-12-04T10:00:00',
  statusCode: 'placed',
  vendorNamesAr: [],
  vendorNamesEn: [],
  fulfilment: 'delivery',
  deliveryMode: 'platform_riders',
  totalPiasters: 0,
  discountPiasters: 0,
  promoCode: '',
  paymentMethod: 'cash',
  itemCount: 3,
  itemPreview: [{ nameAr: 'أ', nameEn: 'A', quantity: 2 }],
  customer: { name: 'n', phone: '010 0000 0001' },
  addressLine: 'a',
  location: { lat: 31.1, lon: 33.8 },
  rider: null,
  cancelReason: '',
  needsConfirmationCall: false,
  ...over,
});

test('an open Marketak-rider delivery can take a rider and be cancelled', () => {
  assert.equal(canAssign(row(), steps), true);
  assert.equal(canCancel(row(), steps), true);
});

test('own-rider and pickup orders take no rider from the admin', () => {
  assert.equal(canAssign(row({ deliveryMode: 'own_riders' }), steps), false);
  assert.equal(canAssign(row({ fulfilment: 'pickup' }), steps), false);
});

test('an order every bag of which is with its rider offers neither assign nor cancel', () => {
  // 0313: a cancel writes no ledger row, so cancelling here would leave the
  // rider's fee unwritten and the customer's cash off the books. The refusal
  // panel is open on exactly these statuses, and that is the door that pays.
  for (const statusCode of ['picked_up', 'on_the_way']) {
    assert.equal(canAssign(row({ statusCode }), steps), false);
    assert.equal(canCancel(row({ statusCode }), steps), false);
    assert.equal(canRefuse(row({ statusCode }), steps), true);
  }
  assert.equal(canAssign(row({ statusCode: 'ready' }), steps), true);
});

test('a two-bag order with one bag in a rider\'s hands offers no change of rider', () => {
  // 0368: the order's status is its earliest open bag, so a bag at ready beside
  // a bag at picked_up reads 'ready'. The server refuses the whole call there -
  // moving the other bag would leave one order on two riders - so the card must
  // not offer it.
  const twoBags = row({ statusCode: 'ready', rider: { name: 'A', phone: '010 0000 0002' }, anyBagPickedUp: true });
  assert.equal(canAssign(twoBags, steps), false);
  // and the one-bag order at ready is untouched: the change is offered there
  const oneBag = row({ statusCode: 'ready', rider: { name: 'A', phone: '010 0000 0002' }, anyBagPickedUp: false });
  assert.equal(canAssign(oneBag, steps), true);
  // a server that has not said (before 0368) keeps today's answer
  assert.equal(canAssign(row({ statusCode: 'ready', anyBagPickedUp: undefined }), steps), true);
});

test('a bag on the counter with a rider on it is still cancellable', () => {
  // no money has been written at ready, and the rider can hand the bag back
  // himself (0155), so the cancel costs him nothing
  assert.equal(canCancel(row({ statusCode: 'ready' }), steps), true);
});

test('a closed order offers neither action', () => {
  assert.equal(canAssign(row({ statusCode: 'delivered' }), steps), false);
  assert.equal(canCancel(row({ statusCode: 'delivered' }), steps), false);
});

test('driver block: assigned, unassigned, own rider, pickup', () => {
  assert.equal(riderSlot(row({ rider: { name: 'r', phone: '1' } })), 'assigned');
  assert.equal(riderSlot(row()), 'unassigned');
  assert.equal(riderSlot(row({ deliveryMode: 'own_riders' })), 'ownRider');
  assert.equal(riderSlot(row({ fulfilment: 'pickup' })), 'pickup');
});

test('tel link keeps digits and a leading plus only', () => {
  assert.equal(telHref('010 0000-0001'), 'tel:01000000001');
  assert.equal(telHref('+20 100 000 0001'), 'tel:+201000000001');
});

test('directions link points at the dropped pin and needs no key', () => {
  const url = directionsUrl({ lat: 31.1, lon: 33.8 });
  assert.equal(url.includes('destination=31.1,33.8'), true);
  assert.equal(url.includes('key='), false);
});

test('hidden items are the quantity the preview leaves out', () => {
  assert.equal(hiddenItemCount(row()), 1);
});

test('elapsed splits into hours and minutes and never goes negative', () => {
  assert.deepEqual(splitElapsed(135), { hours: 2, minutes: 15 });
  assert.deepEqual(splitElapsed(-4), { hours: 0, minutes: 0 });
});

test('the release is offered only while the hold is on', () => {
  // a flagged customer's order is held: every bag is hidden from the shop until
  // an admin releases it (0025, 0198)
  assert.equal(canConfirm(row({ needsConfirmationCall: true })), true);
  assert.equal(canConfirm(row({ needsConfirmationCall: false })), false);
});

test('a release is never recorded without a reason', () => {
  assert.equal(releaseNoteProblem('Confirmed by phone'), null);
  assert.equal(releaseNoteProblem('   '), 'noteRequired');
  assert.equal(releaseNoteProblem('x'.repeat(201)), 'noteTooLong');
});
