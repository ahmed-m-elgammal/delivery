import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';
import { cardLateLine } from '../src/features/admin-orders/presentation/plain-orders.ts';
import type { LatePart } from '../src/features/admin-orders/presentation/plain-orders.ts';

const read = (path: string) => readFileSync(new URL(path, import.meta.url), 'utf8');
const card = read('../src/features/admin-orders/presentation/components/OrderCard.tsx');
const list = read('../src/features/admin-orders/presentation/components/OrdersListView.tsx');

const late: LatePart = { overMin: 12.4, waitingOn: 'rider', asOf: '2026-12-05T09:00:00.000Z' };
const print = (value: number) => String(Math.round(value));

test('the number the card prints changes when the clock crosses a minute', () => {
  const t0 = new Date(late.asOf).getTime();
  assert.equal(cardLateLine(late, t0, print).over, '12');
  assert.equal(cardLateLine(late, t0 + 60_000, print).over, '13');
});

test('the card takes its late line from the clock it is handed, never from the payload', () => {
  assert.match(card, /cardLateLine\(late, now,/);
  assert.doesNotMatch(card, /lateMinutesNow\(/);
});

test('the list ticks the clock the card is handed, at least once a minute', () => {
  assert.match(list, /const now = useNow\(CLOCK_TICK_MS\);/);
  assert.match(list, /now=\{now\}/);
  const tick = list.match(/const CLOCK_TICK_MS = ([\d_]+);/);
  assert.ok(tick, 'the list has no tick interval');
  assert.ok(Number(tick[1].replace(/_/g, '')) <= 60_000, 'the list ticks slower than a minute');
});
