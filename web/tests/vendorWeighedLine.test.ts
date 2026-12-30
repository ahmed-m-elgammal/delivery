// Selling by the kilo reaches the shop's card. The supermarket packs 500 g
// against a kilo at the counter from the card on its board, so the amount has
// to be on the line it reads: order_items.ordered_grams (0369), read through
// vendor_card_json (0381). A line sold by the piece says nothing rather than a
// zero, and a payload from a server without 0381 draws no amount either.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { createElement } from 'react';
import './harness/register.mjs';

const { renderToStaticMarkup } = await import('react-dom/server');
const { LocaleProvider } = await import('@/i18n');
const { OrderCard } = await import('@/features/orders/presentation/components/OrderCard');

interface Line {
  nameAr: string;
  nameEn: string;
  quantity: number;
  orderedGrams?: number | null;
}

const RICE: Line = { nameAr: 'أرز مصري', nameEn: 'Egyptian rice', quantity: 1 };
const KOFTA: Line = { nameAr: 'كفتة', nameEn: 'Kofta', quantity: 2 };

function placedOrder(lines: Line[]) {
  return {
    partId: 'part-1',
    number: '1042',
    statusCode: 'accepted',
    status: 'preparing',
    fulfilment: 'delivery',
    deliveryMode: 'platform_riders',
    lines,
    itemCount: lines.reduce((sum, line) => sum + line.quantity, 0),
    totalPiasters: 9000,
    payment: 'cash_on_delivery',
    areaAr: 'شارع السلام',
    areaEn: 'El Salam St',
    placedAt: '2026-12-17T08:00:00Z',
    acceptDeadlineAt: '2026-12-17T08:02:00Z',
    acceptedAt: '2026-12-17T08:01:00Z',
    prepMinutes: 20,
    rider: null,
    customer: { name: 'Mona Adel', phone: '01000095001' },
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

test('a weighed line says how much to weigh, on the line itself', () => {
  const html = markup(placedOrder([{ ...RICE, orderedGrams: 500 }, KOFTA]));
  assert.match(html, /Egyptian rice/);
  assert.match(html, /500 g/);
});

test('a kilo reads as a kilo, not as 1000 g', () => {
  const html = markup(placedOrder([{ ...RICE, orderedGrams: 1000 }]));
  assert.match(html, /1 kg/);
  assert.doesNotMatch(html, /1000 g/);
});

test('the Arabic card says the amount in Arabic, in Western digits', () => {
  const html = markup(placedOrder([{ ...RICE, orderedGrams: 500 }]), 'ar');
  assert.match(html, /500 جم/);
});

test('two bags show what one weighs, not the line total', () => {
  // ordered_grams is the amount TIMES the quantity (0369 writes w.grams *
  // l.qty) and the line already starts with the count: "2× Vine tomatoes" with
  // "1 kg" under it reads as two kilos, and the customer's cart shows 500 g
  // beside the same count.
  const html = markup(
    placedOrder([
      { nameAr: 'طماطم بلدي', nameEn: 'Vine tomatoes', quantity: 2, orderedGrams: 1000 },
    ]),
  );
  assert.match(html, /500 g/);
  assert.doesNotMatch(html, /1 kg/);
});

test('a total that does not divide shows no amount, not a rounded one', () => {
  // 0369 writes w.grams * l.qty, so a stored total always divides by the count.
  // A row that does not - hand-written, or written by a later path that forgets
  // the rule - has no per-unit amount, and a rounded one is a number the packer
  // would weigh to. The card says nothing instead.
  const html = markup(
    placedOrder([
      { nameAr: 'طماطم بلدي', nameEn: 'Vine tomatoes', quantity: 2, orderedGrams: 1001 },
    ]),
  );
  assert.match(html, /Vine tomatoes/);
  assert.doesNotMatch(html, /\d+ g\b/);
  assert.doesNotMatch(html, /\d+ kg\b/);
});

test('a line sold by the piece carries no amount, not a zero', () => {
  const html = markup(placedOrder([KOFTA]));
  assert.match(html, /Kofta/);
  assert.doesNotMatch(html, /\d+ g\b/);
  assert.doesNotMatch(html, /\d+ kg\b/);
});

test('a card from a server without 0381 draws no amount either', () => {
  // the field is absent, and a null is the same thing as absent: a card the
  // shop already has must not grow a weight it never had
  assert.doesNotMatch(markup(placedOrder([{ ...RICE, orderedGrams: null }])), /\d+ g\b/);
  assert.doesNotMatch(markup(placedOrder([RICE])), /\d+ g\b/);
});
