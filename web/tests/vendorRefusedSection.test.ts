// The vendor's refused section (0217). A refused part leaves the live board, so
// without this the vendor's food vanishes with no word and no payout line. The
// reason is the CODE the server sends - never the admin's free text, which can
// carry customer details - and the second line says whether the vendor is paid
// for the food out of the refusal.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { createElement } from 'react';
import './harness/register.mjs';

const { renderToStaticMarkup } = await import('react-dom/server');
const { LocaleProvider } = await import('@/i18n');
const { RefusedSection } = await import(
  '@/features/orders/presentation/components/RefusedSection'
);
const { parseBoard, parseRefused } = await import(
  '@/features/orders/domain/order-card'
);

function wire(over: Record<string, unknown> = {}) {
  return {
    part_id: 'part-1',
    number: '1042',
    reason: 'wrong_item',
    at: '2026-12-04T18:00:00Z',
    food_piasters: 8000,
    payer_food: 'platform',
    vendor_paid: true,
    item_count: 2,
    customer_name: 'Mona Hassan',
    ...over,
  };
}

function markup(parts: unknown[]) {
  return renderToStaticMarkup(
    createElement(LocaleProvider, {
      initialLocale: 'en',
      children: createElement(RefusedSection, { parts: parts as never }),
    }),
  );
}

test('the reason code reaches the row, and never the admin free text', () => {
  const part = parseRefused(wire() as never);
  assert.equal(part.reasonCode, 'wrong_item');
  assert.equal(part.foodPiasters, 8000);
  assert.equal(part.vendorPaid, true);
  // the wire carries no free-text field for a vendor, and nothing here reads one
  assert.equal('note' in part, false);
});

test('a board with no refusals sends an empty list, not a missing field', () => {
  const board = parseBoard({
    orders: [],
    refused: null,
    today_sales_piasters: 0,
    server_time: '2026-12-04T18:00:00Z',
  } as never);
  assert.deepEqual(board.refused, []);
});

test('the section says the reason in words and that the vendor is paid', () => {
  const html = markup([parseRefused(wire() as never)]);
  assert.match(html, /Wrong item/);
  assert.match(html, /You are paid for this food/);
  assert.doesNotMatch(html, /wrong_item/);
});

test('a vendor bearing the cost is told so, not left to infer it', () => {
  const html = markup([
    parseRefused(wire({ payer_food: 'vendor', vendor_paid: false }) as never),
  ]);
  assert.match(html, /You bear the cost of this food/);
  assert.doesNotMatch(html, /You are paid for this food/);
});

test('a board with no refusals draws no section at all', () => {
  assert.equal(markup([]), '');
});
