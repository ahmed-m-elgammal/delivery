// The customer's note on the admin's order card: the order's own note
// (orders.note, 0232) and the note on a line (order_items.note), both read
// through admin_order_json (0233). The admin takes the complaint, so the words
// are on the card instead of in a database console.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';
import { createElement } from 'react';
import './harness/register.mjs';

const { renderToStaticMarkup } = await import('react-dom/server');
const { LocaleProvider } = await import('@/i18n');
const { OrderCard } = await import(
  '@/features/admin-orders/presentation/components/OrderCard'
);

const NOTE_LABEL_EN = 'Customer note';
const NOTE_LABEL_AR = 'ملاحظة العميل';
const ORDER_NOTE = 'Call me when you arrive, the gate is locked.';

const steps = [
  { code: 'placed', labelKey: 'admin.orders.step.placed', tone: 'warning', isFinal: false },
  { code: 'cancelled', labelKey: 'admin.orders.step.cancelled', tone: 'error', isFinal: true },
];

const actions = {
  listRiders: async () => [],
  assignRider: async () => ({ ok: false, reason: 'unavailable' }),
  cancelOrder: async () => ({ ok: false, reason: 'unavailable' }),
  listParts: async () => [],
  recordRefusal: async () => ({ ok: false, reason: 'partNotFound' }),
};

function row(over: Record<string, unknown> = {}) {
  return {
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
    itemCount: 2,
    itemPreview: [{ nameAr: 'بيتزا', nameEn: 'Pizza', quantity: 2 }],
    customer: { name: 'Mona Hassan', phone: '01000095001' },
    addressLine: '12 Nile St, Giza',
    location: null,
    rider: null,
    needsConfirmationCall: false,
    ...over,
  };
}

function markup(orderRow: Record<string, unknown>, locale: 'ar' | 'en' = 'en') {
  return renderToStaticMarkup(
    createElement(LocaleProvider, {
      initialLocale: locale,
      children: createElement(OrderCard, {
        row: orderRow,
        steps,
        now: Date.parse('2026-12-17T09:05:00Z'),
        actions,
      } as never),
    }),
  );
}

test('the card shows the order note, isolated as free text', () => {
  const html = markup(row({ note: ORDER_NOTE }));
  assert.match(html, new RegExp(NOTE_LABEL_EN));
  assert.match(html, new RegExp(`dir="auto"[^>]*>${ORDER_NOTE}`));
});

test('the Arabic card labels it in Arabic', () => {
  const html = markup(row({ note: ORDER_NOTE }), 'ar');
  assert.match(html, new RegExp(NOTE_LABEL_AR));
  assert.match(html, new RegExp(ORDER_NOTE));
});

test('a line note rides on that line, in the item summary', () => {
  const html = markup(
    row({ itemPreview: [{ nameAr: 'بيتزا', nameEn: 'Pizza', quantity: 2, note: 'no olives' }] }),
  );
  // admin.orders.itemLineNote names the line the note belongs to
  assert.match(html, /Pizza: no olives/);
});

test('a 500-character line note stays in its title while the dishes remain', () => {
  const long = 'No onions, extra bread, and please '.repeat(20).slice(0, 500);
  assert.equal(long.length, 500);
  const html = markup(
    row({
      itemPreview: [
        { nameAr: 'فراخ مشوية', nameEn: 'Grilled chicken', quantity: 2, note: long },
        { nameAr: 'بطاطس', nameEn: 'Fries', quantity: 1 },
      ],
    }),
  );
  const lineText = `Grilled chicken: ${long}`;
  assert.ok(html.includes(lineText));
  assert.ok(html.includes(`title="${lineText}"`));
  assert.match(html, /Grilled chicken/);
  assert.match(html, /Fries/);

  const css = readFileSync(
    new URL('../src/features/admin-orders/presentation/components/order-card.module.css', import.meta.url),
    'utf8',
  );
  const start = css.indexOf('.itemNote {');
  const rule = css.slice(start, css.indexOf('}', start));
  assert.match(rule, /-webkit-line-clamp:\s*2/);
  assert.match(rule, /overflow:\s*hidden/);
});

test('no note and a blank note both leave the card without a note block', () => {
  assert.doesNotMatch(markup(row()), new RegExp(NOTE_LABEL_EN));
  assert.doesNotMatch(markup(row({ note: '  ' })), new RegExp(NOTE_LABEL_EN));
  assert.doesNotMatch(markup(row({ note: null })), new RegExp(NOTE_LABEL_EN));
});
