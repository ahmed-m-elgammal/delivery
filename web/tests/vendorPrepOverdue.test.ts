import assert from 'node:assert/strict';
import { test } from 'node:test';
import { prepOverdueMinutes } from '../src/features/orders/domain/card-view.ts';

const acceptedAt = '2026-12-05T09:00:00.000Z';
const at = (minutes: number) => Date.parse(acceptedAt) + minutes * 60_000;

test('a cooking order inside its prep time is not late', () => {
  const order = { status: 'preparing', acceptedAt, prepMinutes: 20 };
  assert.equal(prepOverdueMinutes(order, at(5), 15), null);
  assert.equal(prepOverdueMinutes(order, at(20), 15), null, 'the minute it is due is still on time');
});

test('a cooking order past its prep time is late, and says by how much', () => {
  const order = { status: 'preparing', acceptedAt, prepMinutes: 20 };
  assert.equal(prepOverdueMinutes(order, at(21), 15), 1);
  assert.equal(prepOverdueMinutes(order, at(140), 15), 120, 'two hours of cooking is 120 minutes late');
});

test('the branch default covers an order with no prep time of its own', () => {
  const order = { status: 'preparing', acceptedAt, prepMinutes: null };
  assert.equal(prepOverdueMinutes(order, at(16), 15), 1);
});

test('only cooking counts: a new order has its own countdown, and a ready one is not the kitchen', () => {
  assert.equal(prepOverdueMinutes({ status: 'new', acceptedAt: null, prepMinutes: 20 }, at(140), 15), null);
  assert.equal(prepOverdueMinutes({ status: 'ready', acceptedAt, prepMinutes: 20 }, at(140), 15), null);
  assert.equal(prepOverdueMinutes({ status: 'preparing', acceptedAt: null, prepMinutes: 20 }, at(140), 15), null);
});

test('a prep time of zero or less cannot make an order late', () => {
  assert.equal(prepOverdueMinutes({ status: 'preparing', acceptedAt, prepMinutes: 0 }, at(140), 15), null);
});

test('a part with nothing to prepare never goes overdue', () => {
  // 0119 accepted it at placement: there was nothing for the vendor to cook, so
  // the chip would accuse them of missing a clock that was never theirs.
  const order = { status: 'preparing', acceptedAt, prepMinutes: 20, needsPreparation: false };
  assert.equal(prepOverdueMinutes(order, at(140), 15), null);
  // and a part that does need preparing still shouts
  assert.equal(prepOverdueMinutes({ ...order, needsPreparation: true }, at(140), 15), 120);
});
