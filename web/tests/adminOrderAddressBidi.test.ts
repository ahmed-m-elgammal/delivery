// An address the customer typed in Latin, on the Arabic admin screen. Without
// isolation the line reverses to "Nile St, Giza 12", which is the wrong street
// number for whoever has to drive there.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { createElement } from 'react';
import './harness/register.mjs';

const { renderToStaticMarkup } = await import('react-dom/server');
const { LocaleProvider } = await import('@/i18n');
const { OrderCard } = await import(
  '@/features/admin-orders/presentation/components/OrderCard'
);

const steps = [
  { code: 'placed', labelKey: 'admin.orders.step.placed', tone: 'warning', isFinal: false },
  { code: 'cancelled', labelKey: 'admin.orders.step.cancelled', tone: 'error', isFinal: true },
];

const row = {
  id: 'o1',
  code: 'MK-BIDI1',
  placedAt: '2026-12-05T09:00:00Z',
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
  itemCount: 3,
  itemPreview: [],
  customer: { name: 'Mona Hassan', phone: '01000095001' },
  addressLine: '12 Nile St, Giza',
  location: null,
  rider: null,
  needsConfirmationCall: false,
};

const actions = {
  listRiders: async () => [],
  assignRider: async () => ({ ok: false, reason: 'unavailable' }),
  cancelOrder: async () => ({ ok: false, reason: 'unavailable' }),
  listParts: async () => [],
  recordRefusal: async () => ({ ok: false, reason: 'partNotFound' }),
};

function markup(locale: 'ar' | 'en') {
  return renderToStaticMarkup(
    createElement(LocaleProvider, {
      initialLocale: locale,
      children: createElement(OrderCard, {
        row,
        steps,
        now: Date.parse(row.placedAt),
        actions,
      } as never),
    }),
  );
}

test('the Arabic card isolates the address so it reads in its own order', () => {
  const html = markup('ar');
  assert.match(html, /dir="auto"[^>]*>12 Nile St, Giza</);
});

test('the English card shows the same address', () => {
  assert.match(markup('en'), /12 Nile St, Giza/);
});
