import assert from 'node:assert/strict';
import { test, type TestContext } from 'node:test';
import {
  OrderRing,
  RING_CYCLE_MS,
  type RingPlayback,
  type RingSink,
} from '../src/features/orders/presentation/order-ring.ts';

/** A sink that records what it was asked to do, and can refuse like a browser. */
function fakeSink() {
  const state = { playback: 'played' as RingPlayback, rings: 0, silences: 0 };
  const sink: RingSink = {
    ring: () => {
      state.rings += 1;
      return state.playback;
    },
    silence: () => {
      state.silences += 1;
    },
  };
  return { sink, state };
}

/** A fixed clock, so a ring cycle is a number and not a wait. */
const start = (t: TestContext) => {
  t.mock.timers.enable({ apis: ['setTimeout', 'Date'], now: 1_000_000 });
};

test('an order already on the screen never rings; one that arrives does', (t) => {
  start(t);
  const { sink, state } = fakeSink();
  const ring = new OrderRing({ sink, stretchMs: 10_000 });
  ring.setEnabled(true);

  ring.sync(['a', 'b']);
  assert.equal(state.rings, 0, 'the board loads with two orders waiting and stays quiet');

  ring.sync(['a', 'b', 'c']);
  assert.equal(state.rings, 1, 'the new order rings at once');
  assert.equal(ring.view().ringing, true);

  t.mock.timers.tick(RING_CYCLE_MS);
  assert.equal(state.rings, 2, 'and keeps ringing while it is still unaccepted');
  ring.dispose();
});

test('two orders landing together ring once, not twice', (t) => {
  start(t);
  const { sink, state } = fakeSink();
  const ring = new OrderRing({ sink, stretchMs: 10_000 });
  ring.setEnabled(true);

  ring.sync([]);
  ring.sync(['a', 'b']);
  assert.equal(state.rings, 1, 'one ring covers both arrivals');

  t.mock.timers.tick(RING_CYCLE_MS);
  assert.equal(state.rings, 2, 'still one ring at a time, not two stacked');
  ring.dispose();
});

test('accepting the order stops the ring, even while older orders wait', (t) => {
  start(t);
  const { sink, state } = fakeSink();
  const ring = new OrderRing({ sink, stretchMs: 60_000 });
  ring.setEnabled(true);

  ring.sync(['old']);
  ring.sync(['old', 'new']);
  assert.equal(state.rings, 1);

  ring.sync(['old']);
  assert.equal(ring.view().ringing, false, 'the accepted order takes the ring with it');
  const afterAccept = state.rings;
  t.mock.timers.tick(RING_CYCLE_MS * 4);
  assert.equal(state.rings, afterAccept, 'and nothing rings after that');
  ring.dispose();
});

test('a muted board stays silent, and muting mid-ring silences it', (t) => {
  start(t);
  const { sink, state } = fakeSink();
  const ring = new OrderRing({ sink, stretchMs: 60_000 });

  ring.sync(['a']);
  ring.sync(['a', 'b']);
  assert.equal(state.rings, 0, 'sound off: a new order does not ring');

  ring.setEnabled(true);
  ring.sync(['a', 'b', 'c']);
  assert.equal(state.rings, 1);

  ring.setEnabled(false);
  assert.equal(ring.view().ringing, false);
  t.mock.timers.tick(RING_CYCLE_MS * 4);
  assert.equal(state.rings, 1, 'switching the sound off stops the ring for good');
  ring.dispose();
});

test('the ring is bounded by the vendor alert window', (t) => {
  start(t);
  const { sink, state } = fakeSink();
  const ring = new OrderRing({ sink, stretchMs: 5_000 });
  ring.setEnabled(true);

  ring.sync([]);
  ring.sync(['a']);
  t.mock.timers.tick(RING_CYCLE_MS);
  assert.equal(state.rings, 2, 'it rings again a cycle later');

  t.mock.timers.tick(RING_CYCLE_MS * 5);
  assert.equal(state.rings, 2, 'and stops when the alert window closes');
  assert.equal(ring.view().ringing, false, 'a forgotten tab goes quiet');
  ring.dispose();
});

test('a ring the browser blocked is reported, never faked, and plays on the tap', (t) => {
  start(t);
  const { sink, state } = fakeSink();
  state.playback = 'blocked';
  const ring = new OrderRing({ sink, stretchMs: 60_000 });
  ring.setEnabled(true);

  ring.sync([]);
  ring.sync(['a']);

  assert.equal(state.rings, 1, 'playback was attempted');
  assert.deepEqual(ring.view(), { ringing: false, blocked: true }, 'the board is told it did not ring');
  t.mock.timers.tick(RING_CYCLE_MS * 3);
  assert.equal(state.rings, 1, 'it does not keep retrying a blocked ring on a timer');

  state.playback = 'played';
  ring.unlocked();
  assert.equal(state.rings, 2, 'the tap rings the order that is still waiting');
  assert.deepEqual(ring.view(), { ringing: true, blocked: false });
  t.mock.timers.tick(RING_CYCLE_MS);
  assert.equal(state.rings, 3);
  ring.dispose();
});

test('a tap after the window closed does not ring a stale order', (t) => {
  start(t);
  const { sink, state } = fakeSink();
  state.playback = 'blocked';
  const ring = new OrderRing({ sink, stretchMs: 5_000 });
  ring.setEnabled(true);

  ring.sync([]);
  ring.sync(['a']);
  t.mock.timers.tick(30_000);

  state.playback = 'played';
  ring.unlocked();
  assert.equal(state.rings, 1, 'no late ring for an order that has waited out its window');
  assert.deepEqual(ring.view(), { ringing: false, blocked: false });
  ring.dispose();
});

test('accepting the blocked order clears the prompt', (t) => {
  start(t);
  const { sink, state } = fakeSink();
  state.playback = 'blocked';
  const ring = new OrderRing({ sink, stretchMs: 60_000 });
  ring.setEnabled(true);

  ring.sync([]);
  ring.sync(['a']);
  assert.equal(ring.view().blocked, true);

  ring.sync([]);
  assert.deepEqual(ring.view(), { ringing: false, blocked: false });
  ring.dispose();
});
