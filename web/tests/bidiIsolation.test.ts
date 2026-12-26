import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';

/**
 * Free text inside an Arabic screen must be its own bidi run.
 *
 * The bug: a vendor board card showed a Latin street address inline in an RTL
 * line and the house number jumped into the wrong segment ("23 Sharia July,
 * Hada'iq El Qobbah" read as "Sharia July, Hada'iq El 23"), because an
 * unisolated left-to-right run is reordered against the paragraph it sits in.
 *
 * These assertions read the components as text, because there is no DOM in this
 * suite: they pin the shape that fixes it, so a later edit that unwraps one of
 * these strings turns this file red instead of turning a customer's address
 * around on a card.
 */
const read = (path: string) => readFileSync(new URL(`../src/${path}`, import.meta.url), 'utf8');

test('BidiText decides the run from its own text and keeps it inside itself', () => {
  const component = read('components/ui/BidiText.tsx');
  assert.match(component, /dir="auto"/);
  assert.match(component, /bidi-text\.module\.css/);
  const css = read('components/ui/bidi-text.module.css');
  assert.match(css, /unicode-bidi:\s*isolate/);
  assert.match(css, /text-align:\s*start/);
});

test('the vendor board card isolates the address, the customer and the dish names', () => {
  const card = read('features/orders/presentation/components/OrderCard.tsx');
  assert.match(card, /<BidiText>\{locale === 'ar' \? order\.areaAr : order\.areaEn\}<\/BidiText>/);
  assert.match(card, /<BidiText>\{order\.customer\.name\}<\/BidiText>/);
  assert.match(card, /<BidiText>\{line\.text\}<\/BidiText>/);
  // the customer's notes are free text too, on the line and on the order (0233)
  // the line note is clamped in the stylesheet, so it carries its whole
  // sentence in the title as well (the words survive the clamp)
  assert.match(
    card,
    /<BidiText className=\{styles\.lineNote\} title=\{line\.note\}>\s*\{line\.note\}\s*<\/BidiText>/,
  );
  assert.match(card, /<BidiText>\{note\}<\/BidiText>/);
  // and it is rendered once, inside that run, not a second time bare
  assert.equal(card.match(/\{locale === 'ar' \? order\.areaAr : order\.areaEn\}/g)?.length, 1);
});

test('the admin order card isolates the address, the names, the reason and the items', () => {
  const card = read('features/admin-orders/presentation/components/OrderCard.tsx');
  assert.match(card, /<BidiText className=\{styles\.address\}>\{row\.addressLine\}<\/BidiText>/);
  assert.match(card, /<BidiText>\{row\.customer\.name\}<\/BidiText>/);
  assert.match(card, /<BidiText>\{row\.rider\.name\}<\/BidiText>/);
  assert.match(card, /<BidiText>\{row\.cancelReason\}<\/BidiText>/);
  assert.match(card, /<BidiText>\{vendorLabel\(row, locale\)\}<\/BidiText>/);
  // the customer's note and each line's note (0233)
  assert.match(card, /<BidiText>\{note\}<\/BidiText>/);
  assert.match(
    card,
    /<BidiText\s+key=\{`\$\{item\.nameEn\}-\$\{index\}`\}\s+className=\{styles\.itemNote\}\s+title=\{lineText\}\s*>\s*\{lineText\}\s*<\/BidiText>/,
  );
});

test('the other screens that show a person or a free note isolate them too', () => {
  assert.match(
    read('features/admin-orders/presentation/components/OrderCardPanels.tsx'),
    /<BidiText>\{rider\.name\}<\/BidiText>/,
  );
  assert.match(
    read('features/admin-orders/presentation/components/RefusalPanel.tsx'),
    /<BidiText>\{locale === 'ar' \? part\.vendorNameAr : part\.vendorNameEn\}<\/BidiText>/,
  );
  assert.match(
    read('features/session/presentation/components/VendorTopBar.tsx'),
    /<BidiText>\{vendorName\}<\/BidiText>/,
  );
  assert.match(read('features/menu-board/presentation/components/BoardCard.tsx'), /<BidiText className=\{styles\.cardName\}>\{name\}<\/BidiText>/);
});
