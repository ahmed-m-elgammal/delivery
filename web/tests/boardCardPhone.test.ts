// The customer's number on the live board. A card in the board's narrowest
// column has no room left beside the name, and a number sharing that row with
// the call button slides under it: the vendor reading the number out to a rider
// loses a digit, in English at the end and in Arabic at the start. The fix is
// structural, so this pins the structure rather than a pixel: the number has
// its own row, outside the row that truncates the name, so nothing can sit over
// it however narrow the column gets.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { createElement } from 'react';
import { JSDOM } from 'jsdom';
import './harness/register.mjs';

const { renderToStaticMarkup } = await import('react-dom/server');
const { LocaleProvider } = await import('@/i18n');
const { BoardCard } = await import('@/features/admin-board/presentation/components/BoardCard');

const steps = [
  { code: 'placed', labelKey: 'admin.orders.step.placed', tone: 'warning', isFinal: false },
  { code: 'cancelled', labelKey: 'admin.orders.step.cancelled', tone: 'error', isFinal: true },
];

const row = {
  id: 'o1',
  code: 'MK-PHONE1',
  placedAt: '2026-12-05T09:00:00Z',
  statusCode: 'placed',
  cancelReason: '',
  vendorNamesAr: ['أبو طارق'],
  vendorNamesEn: ['Abu Tarek'],
  fulfilment: 'delivery',
  deliveryMode: 'platform_riders',
  totalPiasters: 16625,
  discountPiasters: 0,
  promoCode: '',
  paymentMethod: 'cash',
  itemCount: 2,
  itemPreview: [],
  customer: { name: 'Mona Hassan', phone: '01025846123' },
  addressLine: '12 Nile St, Giza',
  location: null,
  rider: null,
  needsConfirmationCall: false,
};

function card(locale: 'ar' | 'en') {
  const html = renderToStaticMarkup(
    createElement(LocaleProvider, {
      initialLocale: locale,
      children: createElement(BoardCard, {
        row,
        steps,
        now: Date.parse(row.placedAt),
        onOpen: () => {},
      } as never),
    }),
  );
  return new JSDOM(html).window.document;
}

for (const locale of ['en', 'ar'] as const) {
  test(`the number has its own row, clear of the call button (${locale})`, () => {
    const doc = card(locale);
    const nameRow = doc.querySelector('.line');
    assert.ok(nameRow, 'the row that truncates the name is still there');
    assert.equal(
      nameRow.querySelector('a[href^="tel:"]'),
      null,
      'the number is not in the truncating row, where the call button can cover it',
    );
    assert.equal(doc.querySelectorAll('a[href^="tel:"]').length, 2, 'the number and the call button both dial');
    const number = doc.querySelector('a[href^="tel:"]:not([aria-label])');
    assert.equal(number?.textContent, '01025846123', 'the whole number is drawn');
    assert.equal(number?.getAttribute('dir'), 'ltr', 'the number reads left to right in both languages');
  });
}
