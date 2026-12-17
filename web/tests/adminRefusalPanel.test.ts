// The refusal panel on the admin order card. It used to offer every part of the
// order, and the server answers wrong_step for a bag that is not at the door, so
// the admin picked a part and read a failure for a call the screen could have
// known would not go through. The panel now offers only the parts
// order_part_outcome (0214) would take, and says so when none is in the window.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { createElement } from 'react';
import './harness/register.mjs';

const { renderToStaticMarkup } = await import('react-dom/server');
const { LocaleProvider } = await import('@/i18n');
const { RefusalPanel } = await import(
  '@/features/admin-orders/presentation/components/RefusalPanel'
);
const { textOf } = await import('./harness/render.ts');

interface Part {
  id: string;
  vendorNameAr: string;
  vendorNameEn: string;
  statusCode: string;
  fulfilment: 'delivery' | 'pickup';
  isHeld: boolean;
}

function part(id: string, statusCode: string, fulfilment: 'delivery' | 'pickup' = 'delivery'): Part {
  return { id, vendorNameAr: `عربي-${id}`, vendorNameEn: `Vendor-${id}`, statusCode, fulfilment, isHeld: false };
}

/** Only the fields the panel reads; the rest of the card state is not its business. */
function card(parts: Part[] | null) {
  return {
    parts,
    refusalReasons: [{ code: 'wrong_item', nameAr: 'صنف غلط', nameEn: 'Wrong item', actors: ['admin'] }],
    refusalFailure: null,
    pending: false,
    confirmRefusal: () => {},
    close: () => {},
  } as never;
}

function markup(parts: Part[] | null, locale: 'en' | 'ar' = 'en') {
  return renderToStaticMarkup(
    createElement(LocaleProvider, {
      initialLocale: locale,
      children: createElement(RefusalPanel, { card: card(parts) }),
    }),
  );
}

test('a part that is not at the door is not offered', () => {
  const html = markup([
    part('at-the-door', 'picked_up'),
    part('still-coming', 'ready'),
    part('settled', 'delivered'),
  ]);
  // the order has three bags, so the picker stays and names the one that counts
  assert.match(html, /Which vendor part/);
  assert.match(html, /Vendor-at-the-door/);
  assert.doesNotMatch(html, /Vendor-still-coming/);
  assert.doesNotMatch(html, /Vendor-settled/);
  assert.doesNotMatch(html, /at the door yet/);
});

test('a selected part that leaves the window is not kept', () => {
  // The panel refreshes while it is open (the board net and realtime), so the
  // bag the admin picked can stop being refusable underneath them. The select
  // then shows the first option, and the button must submit that one - not the
  // id that is no longer offered.
  const stillThere = part('still-there', 'picked_up');
  const gone = part('gone', 'delivered');
  const view = renderToStaticMarkup(
    createElement(LocaleProvider, {
      initialLocale: 'en',
      children: createElement(RefusalPanel, { card: card([gone, stillThere]) }),
    }),
  );
  assert.match(view, /Vendor-still-there/);
  assert.doesNotMatch(view, /Vendor-gone/);
});

test('two parts at the door keep the picker, with both in it', () => {
  const html = markup([part('one', 'picked_up'), part('two', 'on_the_way'), part('three', 'placed')]);
  assert.match(html, /Which vendor part/);
  assert.match(html, /Vendor-one/);
  assert.match(html, /Vendor-two/);
  assert.doesNotMatch(html, /Vendor-three/);
});

test('a pickup part is offered at the counter, not on the way', () => {
  const html = markup([part('counter', 'ready_for_pickup', 'pickup'), part('moving', 'picked_up', 'pickup')]);
  assert.match(html, /Vendor-counter/);
  assert.doesNotMatch(html, /Vendor-moving/);
});

test('with nothing in the window the panel says why and cannot be confirmed', () => {
  const html = markup([part('still-coming', 'ready'), part('settled', 'delivered')]);
  const text = textOf(html);
  assert.match(text, /No bag of this order is at the door yet/);
  assert.doesNotMatch(text, /Vendor-still-coming/);
  // an empty picker is not left on the panel
  assert.doesNotMatch(html, /<select[^>]*><\/select>/);
  assert.doesNotMatch(text, /Which vendor part/);
  // the write is disabled rather than offered and then refused by the server
  const confirm = /<button[^>]*>Yes, record the refusal<\/button>/.exec(html);
  assert.ok(confirm, 'the confirm button is on the panel');
  assert.match(confirm[0], /disabled/);
});

test('the sentence is in Arabic too', () => {
  const text = textOf(markup([part('still-coming', 'ready')], 'ar'));
  assert.match(text, /مفيش جزء من الطلب ده عند الباب لسه/);
});

test('parts still loading shows the loading line, not the empty-window line', () => {
  const text = textOf(markup(null));
  assert.doesNotMatch(text, /at the door yet/);
});
