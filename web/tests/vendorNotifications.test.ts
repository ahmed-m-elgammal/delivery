import assert from 'node:assert/strict';
import { test } from 'node:test';
import {
  EMPTY_FEED,
  markSeen,
  noticeState,
  noticeStateKey,
  parseFeed,
  unseenIds,
  type VendorNotification,
} from '../src/features/vendor-notifications/domain/notification.ts';

const row = (id: string, over: Partial<VendorNotification> = {}): VendorNotification => ({
  id,
  partId: `part-${id}`,
  orderCode: 'MK-1A2B3C',
  itemCount: 2,
  createdAt: '2026-12-21T12:41:00Z',
  readAt: null,
  partStatus: 'placed',
  ...over,
});

test('the server payload is read defensively', () => {
  const feed = parseFeed({
    unread: 2,
    items: [
      { id: 'a', part_id: 'p1', order_code: 'MK-AAAAAA', item_count: 3, created_at: 't', read_at: null, part_status: 'placed' },
      // a row with no id cannot be marked seen, so it is dropped rather than drawn
      { order_code: 'MK-BBBBBB' },
      { id: 'b', order_code: 'MK-CCCCCC' },
    ],
  });
  assert.equal(feed.items.length, 2);
  assert.deepEqual(feed.items.map((item) => item.id), ['a', 'b']);
  assert.equal(feed.items[0].itemCount, 3);
  assert.equal(feed.items[1].itemCount, 0);
  assert.equal(feed.items[1].readAt, null);
  assert.equal(feed.unread, 2);
});

test('an empty or missing payload reads as nothing yet, never as an error', () => {
  assert.deepEqual(parseFeed(null), EMPTY_FEED);
  assert.deepEqual(parseFeed({ items: [] }), EMPTY_FEED);
  assert.deepEqual(parseFeed({ unread: 'two' }).unread, 0);
});

test('the state comes from the step the part is on now, not from the row', () => {
  assert.equal(noticeState(row('a', { partStatus: 'placed' })), 'waiting');
  assert.equal(noticeState(row('a', { partStatus: 'accepted' })), 'taken');
  assert.equal(noticeState(row('a', { partStatus: 'preparing' })), 'taken');
  assert.equal(noticeState(row('a', { partStatus: 'ready' })), 'taken');
  assert.equal(noticeState(row('a', { partStatus: 'ready_for_pickup' })), 'taken');
  assert.equal(noticeState(row('a', { partStatus: 'delivered' })), 'done');
  assert.equal(noticeState(row('a', { partStatus: 'cancelled' })), 'done');
  // a part that is gone cannot still be waiting for anyone
  assert.equal(noticeState(row('a', { partStatus: null })), 'done');
});

test('every state has its own words, in the dictionary', () => {
  assert.equal(noticeStateKey(row('a', { partStatus: 'placed' })), 'notif.stateWaiting');
  assert.equal(noticeStateKey(row('a', { partStatus: 'preparing' })), 'notif.stateTaken');
  assert.equal(noticeStateKey(row('a', { partStatus: 'delivered' })), 'notif.stateDone');
});

test('only unseen rows count, and seeing them keeps them in the list', () => {
  const feed = {
    unread: 2,
    items: [row('a'), row('b', { readAt: '2026-12-21T12:50:00Z' }), row('c')],
  };
  assert.deepEqual(unseenIds(feed), ['a', 'c']);

  const after = markSeen(feed, ['a'], '2026-12-21T13:00:00Z');
  assert.equal(after.unread, 1);
  assert.equal(after.items.length, 3, 'a row that was seen is still shown');
  assert.equal(after.items[0].readAt, '2026-12-21T13:00:00Z');
  assert.equal(after.items[2].readAt, null, 'another row is untouched');
  assert.equal(feed.items[0].readAt, null, 'the feed handed in is not mutated');
});

test('marking nothing seen changes nothing', () => {
  const feed = { unread: 1, items: [row('a')] };
  assert.equal(markSeen(feed, [], '2026-12-21T13:00:00Z'), feed);
});

test('a second pass does not recount a row already seen', () => {
  const seen = markSeen({ unread: 1, items: [row('a')] }, ['a'], '2026-12-21T13:00:00Z');
  const again = markSeen(seen, ['a'], '2026-12-21T13:05:00Z');
  assert.equal(again.unread, 0);
  assert.equal(again.items[0].readAt, '2026-12-21T13:00:00Z', 'the first moment it was seen is kept');
});
