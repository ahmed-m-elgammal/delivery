// The scheduled time on the vendor's live card (0356). An order placed for a
// chosen slot carries orders.scheduled_for, and the kitchen is the side that
// has to cook it at the right hour: a home kitchen takes orders for a time and
// cannot cook several in one rush. The card says when the order is for, in the
// place the card already keeps its timings, and an order for now grows no line
// at all.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { createElement } from 'react';
import './harness/register.mjs';

const { renderToStaticMarkup } = await import('react-dom/server');
const { LocaleProvider } = await import('@/i18n');
const { formatClock } = await import('@/lib/format');
const { OrderCard } = await import('@/features/orders/presentation/components/OrderCard');

// 19:00 in Cairo. The card prints the dashboard's own clock, which is the
// browser's, so the expectation is built with the same formatter.
const SLOT = '2026-12-17T17:00:00Z';

function placedOrder(over: Record<string, unknown> = {}) {
  return {
    partId: 'part-1',
    number: '1042',
    statusCode: 'placed',
    status: 'new',
    fulfilment: 'delivery',
    deliveryMode: 'platform_riders',
    lines: [{ nameAr: 'كشري', nameEn: 'Koshary', quantity: 2 }],
    itemCount: 2,
    totalPiasters: 8500,
    payment: 'cash_on_delivery',
    areaAr: 'شارع السلام',
    areaEn: 'El Salam St',
    placedAt: '2026-12-17T08:00:00Z',
    scheduledFor: null,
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

test('a card for a chosen slot says when the order is for', () => {
  const html = markup(placedOrder({ scheduledFor: SLOT }));
  assert.match(html, new RegExp(`Scheduled for ${formatClock(SLOT, 'en')}`));
});

test('and says it in Arabic', () => {
  const html = markup(placedOrder({ scheduledFor: SLOT }), 'ar');
  assert.match(html, new RegExp(`مجدول الساعة ${formatClock(SLOT, 'ar')}`));
});

test('an order for now grows no scheduled line at all', () => {
  // no empty field, no dash and no "as soon as possible" where there was
  // nothing: the card reads exactly as it did before this line existed
  const html = markup(placedOrder());
  assert.doesNotMatch(html, /Scheduled for/);
  assert.doesNotMatch(html, /مجدول/);
  // the rest of the card is untouched
  assert.match(html, /Koshary/);
});
