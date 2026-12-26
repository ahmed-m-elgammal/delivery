// The customer's note on the vendor's live card: one for the whole order
// (orders.note, 0232) and one per line (order_items.note, 0006), both read
// through vendor_card_json (0233). The kitchen is the side that has to read
// them, and a card the customer wrote nothing on must not grow an empty label.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';
import { createElement } from 'react';
import './harness/register.mjs';

const { renderToStaticMarkup } = await import('react-dom/server');
const { LocaleProvider } = await import('@/i18n');
const { OrderCard } = await import('@/features/orders/presentation/components/OrderCard');

const NOTE_LABEL_EN = 'Customer note';
const NOTE_LABEL_AR = 'ملاحظة العميل';
const ORDER_NOTE = 'Please ring twice, the lift is broken.';
const LINE_NOTE = 'No onions on this one';

function placedOrder(over: Record<string, unknown> = {}) {
  return {
    partId: 'part-1',
    number: '1042',
    statusCode: 'placed',
    status: 'new',
    fulfilment: 'delivery',
    deliveryMode: 'platform_riders',
    lines: [{ nameAr: 'شاورما فراخ', nameEn: 'Chicken shawarma', quantity: 2 }],
    itemCount: 2,
    totalPiasters: 8500,
    payment: 'cash_on_delivery',
    areaAr: 'شارع السلام',
    areaEn: 'El Salam St',
    placedAt: '2026-12-17T08:00:00Z',
    acceptDeadlineAt: '2026-12-17T08:02:00Z',
    acceptedAt: null,
    prepMinutes: null,
    rider: null,
    customer: { name: 'Mona Adel', phone: '01000095001' },
    ...over,
  };
}

function markup(order: Record<string, unknown>, locale: 'ar' | 'en' = 'en') {
  return renderToStaticMarkup(
    createElement(LocaleProvider, {
      initialLocale: locale,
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

test('the card shows the order note under a label, as its own text run', () => {
  const html = markup(placedOrder({ note: ORDER_NOTE }));
  assert.match(html, new RegExp(NOTE_LABEL_EN));
  // free text the customer typed: isolated, so it cannot reorder the card
  assert.match(html, new RegExp(`dir="auto"[^>]*>${ORDER_NOTE}`));
});

test('the label is Arabic on the Arabic card', () => {
  const html = markup(placedOrder({ note: ORDER_NOTE }), 'ar');
  assert.match(html, new RegExp(NOTE_LABEL_AR));
  assert.match(html, new RegExp(ORDER_NOTE));
});

test('a line note sits with its own line, not in a list of its own', () => {
  const html = markup(
    placedOrder({
      lines: [
        { nameAr: 'شاورما فراخ', nameEn: 'Chicken shawarma', quantity: 2, note: LINE_NOTE },
        { nameAr: 'بيبسي', nameEn: 'Pepsi', quantity: 1 },
      ],
    }),
  );
  assert.match(html, /Chicken shawarma/);
  assert.match(html, new RegExp(LINE_NOTE));
  // the order-level label belongs to the order's note only
  assert.doesNotMatch(html, new RegExp(NOTE_LABEL_EN));
});

test('a long line note is all there, and gives way rather than the items', () => {
  // the app holds a line note to 500 characters, so this is the worst case a
  // customer can send: the words are in the markup (nothing is cut before CSS)
  // and in the element's title, and the stylesheet clamps what is drawn
  const long = 'No onions, extra bread, and please '.repeat(12).slice(0, 500);
  const html = markup(
    placedOrder({
      lines: [
        { nameAr: 'شاورما فراخ', nameEn: 'Chicken shawarma', quantity: 2, note: long },
      ],
    }),
  );
  assert.ok(html.includes(long), 'the whole note reaches the card');
  assert.ok(
    html.includes(`title="${long}"`),
    'the whole note is reachable on a pointer device',
  );

  const css = readFileSync(
    new URL(
      '../src/features/orders/presentation/components/orders.module.css',
      import.meta.url,
    ),
    'utf8',
  );
  const start = css.indexOf('.lineNote {');
  const rule = css.slice(start, css.indexOf('}', start));
  assert.match(rule, /-webkit-line-clamp:\s*2/);
  assert.match(rule, /overflow:\s*hidden/);
});

test('a card with no note carries no label and no empty block', () => {
  // a payload from a server without 0233 sends no field at all, and a note that
  // is only spaces is the same thing as no note
  assert.doesNotMatch(markup(placedOrder()), new RegExp(NOTE_LABEL_EN));
  assert.doesNotMatch(markup(placedOrder({ note: '   ' })), new RegExp(NOTE_LABEL_EN));
  assert.doesNotMatch(markup(placedOrder({ note: null })), new RegExp(NOTE_LABEL_EN));
});
