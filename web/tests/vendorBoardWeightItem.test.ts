// A weighed item on the vendor's own board.
//
// The board card shows the cheapest size, and a weighed item's variant row is
// priced zero on purpose: the kilo price is the money. So a supermarket that
// set rice up at 45 a kilo opened its own board and read 0 EGP, with no
// "per kg" and none of the amounts it had just set. The card has to show the
// kilo price for a weighed item and never go through the size price at all.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { createElement } from 'react';
import { JSDOM } from 'jsdom';
import './harness/register.mjs';

const { renderToStaticMarkup } = await import('react-dom/server');
const { LocaleProvider } = await import('@/i18n');
const { BoardCard } = await import(
  '@/features/menu-board/presentation/components/BoardCard'
);
type MenuItem = import('@/features/menu/domain/menu').MenuItem;

const weighed: MenuItem = {
  id: 'rice',
  categoryId: 'grains',
  nameAr: 'رز',
  nameEn: 'Rice',
  available: true,
  needsPreparation: true,
  pendingEdit: false,
  imageKey: '',
  pendingPhotoKey: '',
  pendingPhotoRemoved: false,
  sortOrder: 1,
  // the anchor variant a weighed line points at: priced zero by design
  variants: [{ id: 'rice-v', labelAr: '', labelEn: '', pricePiasters: 0 }],
  soldByWeight: true,
  pricePerKgPiasters: 4500,
  weightGrams: [250, 500, 1000],
};

const plain: MenuItem = {
  ...weighed,
  id: 'tea',
  nameAr: 'شاي',
  nameEn: 'Tea',
  variants: [{ id: 'tea-v', labelAr: '', labelEn: '', pricePiasters: 1500 }],
  soldByWeight: false,
  pricePerKgPiasters: null,
  weightGrams: [],
};

function html(item: MenuItem, locale: 'ar' | 'en') {
  const dom = new JSDOM('<!doctype html><html><body></body></html>');
  globalThis.window = dom.window as unknown as typeof globalThis.window;
  globalThis.document = dom.window.document;
  return renderToStaticMarkup(
    createElement(LocaleProvider, {
      initialLocale: locale,
      children: createElement(BoardCard, {
        item,
        pendingLabel: null,
        dragging: false,
        onOpen: () => {},
        onActions: () => {},
        onPress: () => {},
        onMove: () => {},
        onEnd: () => {},
      }),
    }),
  );
}

test('a weighed item shows its kilo price, not the zero its variant carries', () => {
  const markup = html(weighed, 'en');
  assert.match(markup, /45/, 'the kilo price is the number on the card');
  assert.doesNotMatch(markup, />\s*0(\.00)?\s*</, 'a zero is not a price');
  assert.match(markup, /per kg/i, 'and it says what the number is');
});

test('the Arabic card says per kilo too', () => {
  const markup = html(weighed, 'ar');
  assert.match(markup, /45/);
  assert.match(markup, /للكيلو/);
});

test('a plain item still shows its own price and no per-kilo', () => {
  const markup = html(plain, 'en');
  assert.match(markup, /15/);
  assert.doesNotMatch(markup, /per kg/i);
});
