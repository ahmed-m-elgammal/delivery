// Wave 1, item 2 on the dispatch screen: an order number opens that order, and
// a list the server cut says how much of it is on screen.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { createElement } from 'react';
import './harness/register.mjs';
const { markup } = await import('./harness/anchors.ts');
const { DispatchView } = await import('../src/features/admin-ops/presentation/components/DispatchView.tsx');
const { ROWS, order, ordersLinks, rowsBehind, dispatchState, waiting } =
  await import('./harness/drill.ts');
const { pageOf } = await import('../src/features/admin-orders/domain/orders.ts');


test('an order number on dispatch opens that order in the orders list', () => {
  const gaps = waiting(3);
  const html = markup(createElement(DispatchView as never, { state: dispatchState(gaps) }));
  const links = ordersLinks(html);
  for (const row of gaps.unassigned) {
    const link = links.find((a) => a.params.get('q') === row.orderCode);
    assert.ok(link, `${row.orderCode} is not a link`);
    const rows = rowsBehind(link.href);
    assert.ok(rows.some((candidate) => candidate.code === row.orderCode), `${row.orderCode} link opens no such order`);
  }
});

test('an order code that two orders share opens both, until the code is unique', () => {
  // Documented, not approved: today's codes are MK- plus six hex characters
  // and two orders can share one, so a code link is not exact. The order_no
  // migration is what makes it exact; this test is here so the day it lands
  // the old behaviour is visible rather than assumed away.
  const twin = order('2026-12-02T13:00:00+02:00', 'placed', { code: ROWS[0]!.code });
  const rows = [...ROWS, twin];
  const query = new URLSearchParams(`q=${encodeURIComponent(ROWS[0]!.code)}`);
  const answer = pageOf(rows, {
    statusCode: null,
    cursor: null,
    size: 50,
    search: { from: '', to: '', fulfilment: null, query: query.get('q') ?? '' },
  });
  assert.equal(answer.rows.length, 2, 'a shared code no longer opens two orders; check whether the migration landed');
});

test('a dispatch list the server capped says so, in both languages, and the tile stays a total', () => {
  const gaps = waiting(200, 340);
  const en = markup(createElement(DispatchView as never, { state: dispatchState(gaps) }));
  assert.match(en, /200 of 340/i, 'English list does not say how many of how many it shows');
  // the tile by its own words: 340 is the server's count of waiting parts, and
  // the measured column in this payload adds up to 200, so a tile built from
  // the chart says 200 here and this assertion is what catches that
  assert.match(
    en,
    /Parts waiting for a rider<\/span><span class="tileValue">340</,
    'the tile does not read the server count of waiting parts',
  );

  const ar = markup(createElement(DispatchView as never, { state: dispatchState(gaps) }), 'ar');
  assert.match(ar, /200 من 340/, 'Arabic list does not say how many of how many it shows');
});

test('a dispatch window with exactly 200 waiting parts does not claim there is more', () => {
  // the server sent all 200 it counted, so there is nothing to warn about
  const html = markup(createElement(DispatchView as never, { state: dispatchState(waiting(200, 200)) }));
  assert.doesNotMatch(html, /more than 200|and there are more|200 or more/i);
  assert.doesNotMatch(html, /oldest 200|200 of/i, 'a complete list still claims it was cut');
});

test('a server that does not say how many are waiting still says the list may be incomplete', () => {
  // An older answer carries no total. The screen cannot know how much was cut,
  // so it says the list may be incomplete rather than naming a cut it cannot
  // prove, and it must not read as a complete list.
  const html = markup(createElement(DispatchView as never, { state: dispatchState(waiting(200, null)) }));
  assert.match(html, /list may be incomplete/i, 'no total and no warning: the list reads as complete');
  assert.doesNotMatch(html, /200 of/i);
  assert.doesNotMatch(html, /shows the oldest 200/i, 'an unknown cut is still claimed as exact');
});

test('a dispatch list under the cap says nothing about a cap', () => {
  const html = markup(createElement(DispatchView as never, { state: dispatchState(waiting(199)) }));
  assert.doesNotMatch(html, /shows the oldest/i);
});
