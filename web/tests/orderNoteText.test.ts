// The note is free text a customer typed. Two things have to hold on the card
// that prints it:
//
//   1. it is text, never markup - a note that arrives as HTML is shown as the
//      characters the customer typed, not as a heading or a script;
//   2. a note with no break opportunity - a pasted link, a 500-character run -
//      wraps inside the card instead of widening it, which on the vendor board
//      and in the day table would push the layout out of the column.
//
// The first is proven by rendering the real cards; the second by rendering the
// long note and by pinning the rule that wraps it, because there is no layout
// engine in this suite.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';
import { createElement } from 'react';
import './harness/register.mjs';

const { renderToStaticMarkup } = await import('react-dom/server');
const { LocaleProvider } = await import('@/i18n');
const { OrderCard: VendorCard } = await import(
  '@/features/orders/presentation/components/OrderCard'
);
const { OrderCard: AdminCard } = await import(
  '@/features/admin-orders/presentation/components/OrderCard'
);

/** A note with nothing to break on, the way a pasted link arrives. */
const LONG_NOTE = `https://example.com/${'a'.repeat(420)}`;
/** A note that is markup, which must be shown as characters. */
const MARKUP_NOTE = '<b>bold</b> & <script>alert(1)</script>';

const vendorOrder = (note: string) => ({
  partId: 'part-1',
  number: '1042',
  statusCode: 'placed',
  status: 'new',
  fulfilment: 'delivery',
  deliveryMode: 'platform_riders',
  lines: [{ nameAr: 'شاورما', nameEn: 'Chicken shawarma', quantity: 2 }],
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
  note,
});

const adminRow = (note: string) => ({
  id: 'o1',
  code: 'MK-NOTE01',
  placedAt: '2026-12-17T09:00:00Z',
  statusCode: 'placed',
  cancelReason: '',
  vendorNamesAr: ['أبو طارق'],
  vendorNamesEn: ['Abu Tarek'],
  fulfilment: 'delivery',
  deliveryMode: 'platform_riders',
  totalPiasters: 12125,
  discountPiasters: 0,
  promoCode: '',
  paymentMethod: 'cash',
  itemCount: 1,
  itemPreview: [{ nameAr: 'بيتزا', nameEn: 'Pizza', quantity: 1 }],
  customer: { name: 'Mona Hassan', phone: '01000095001' },
  addressLine: '12 Nile St, Giza',
  location: null,
  rider: null,
  needsConfirmationCall: false,
  note,
});

const steps = [
  { code: 'placed', labelKey: 'admin.orders.step.placed', tone: 'warning', isFinal: false },
];

const actions = {
  listRiders: async () => [],
  assignRider: async () => ({ ok: false, reason: 'unavailable' }),
  cancelOrder: async () => ({ ok: false, reason: 'unavailable' }),
  listParts: async () => [],
  recordRefusal: async () => ({ ok: false, reason: 'partNotFound' }),
};

const vendorMarkup = (note: string) =>
  renderToStaticMarkup(
    createElement(LocaleProvider, {
      initialLocale: 'en',
      children: createElement(VendorCard, {
        order: vendorOrder(note),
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

const adminMarkup = (note: string) =>
  renderToStaticMarkup(
    createElement(LocaleProvider, {
      initialLocale: 'en',
      children: createElement(AdminCard, {
        row: adminRow(note),
        steps,
        now: Date.parse('2026-12-17T09:05:00Z'),
        actions,
      } as never),
    }),
  );

test('a long unbroken note is drawn whole on the vendor card', () => {
  const html = vendorMarkup(LONG_NOTE);
  assert.ok(html.includes(LONG_NOTE), 'the note is printed as it was written');
});

test('a long unbroken note is drawn whole on the admin card', () => {
  const html = adminMarkup(LONG_NOTE);
  assert.ok(html.includes(LONG_NOTE));
});

test('a note that looks like markup is shown as text on the vendor card', () => {
  const html = vendorMarkup(MARKUP_NOTE);
  // escaped, and never as a tag the browser would render
  assert.match(html, /&lt;b&gt;bold&lt;\/b&gt;/);
  assert.ok(!html.includes('<b>bold</b>'));
  assert.ok(!html.includes('<script>alert(1)</script>'));
  assert.match(html, /&lt;script&gt;alert\(1\)&lt;\/script&gt;/);
});

test('a note that looks like markup is shown as text on the admin card', () => {
  const html = adminMarkup(MARKUP_NOTE);
  assert.match(html, /&lt;b&gt;bold&lt;\/b&gt;/);
  assert.ok(!html.includes('<b>bold</b>'));
  assert.ok(!html.includes('<script>alert(1)</script>'));
});

// No layout engine here, so the wrap itself is pinned at the rule that does it:
// a card is a flex column with min-width auto, and a note with no break
// opportunity would otherwise widen it.
test('every rule that prints a note wraps it', () => {
  const files: [string, number][] = [
    ['features/orders/presentation/components/orders.module.css', 2],
    ['features/admin-orders/presentation/components/order-card.module.css', 2],
    ['features/orders/presentation/components/history.module.css', 1],
  ];
  for (const [path, expected] of files) {
    const css = readFileSync(new URL(`../src/${path}`, import.meta.url), 'utf8');
    const count = css.match(/overflow-wrap:\s*anywhere/g)?.length ?? 0;
    assert.equal(count, expected, `${path} wraps ${expected} note rule(s)`);
  }
});
