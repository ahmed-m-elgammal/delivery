import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';

const css = readFileSync(
  new URL('../src/features/menu/presentation/components/menu.module.css', import.meta.url),
  'utf8',
);
const view = readFileSync(
  new URL('../src/features/menu/presentation/components/MenuView.tsx', import.meta.url),
  'utf8',
);

/** Everything from the phone media block down, where the compact overrides live. */
function phoneBlock(source: string): string {
  const at = source.lastIndexOf('@media (max-width: 719px)');
  assert.notEqual(at, -1, 'no phone block');
  return source.slice(at);
}

function orderOf(selector: string): number {
  const phone = phoneBlock(css);
  const at = phone.indexOf(selector);
  assert.notEqual(at, -1, `${selector} has no phone rule`);
  const match = /order:\s*(\d+)/.exec(phone.slice(at, phone.indexOf('}', at)));
  assert.ok(match, `${selector} sets no order`);
  return Number(match[1]);
}

test('the items come before the card that explains the menu', () => {
  assert.ok(orderOf('.page > .list') < orderOf('.page > .summary'), 'the list is painted first');
});

test('search and the category chips stay above the list, and the imports below it', () => {
  assert.ok(orderOf('.search') < orderOf('.page > .list'), 'search reaches the list');
  assert.ok(orderOf('.page > .categories') < orderOf('.page > .list'), 'the chips filter the list');
  assert.ok(orderOf('.actions') > orderOf('.page > .list'), 'the import routes follow the list');
});

test('the category chips are one row that scrolls sideways on a phone', () => {
  const phone = phoneBlock(css);
  const at = phone.indexOf('.page > .categories');
  const rule = phone.slice(at, phone.indexOf('}', at));
  assert.ok(rule.includes('flex-wrap: nowrap'), 'one row');
  assert.ok(rule.includes('overflow-x: auto'), 'and it scrolls');
  assert.ok(phone.includes('.page > .categories > *'), 'the chips keep their width');
});

test('the toolbar stops being a box so its two halves can split', () => {
  assert.ok(/\.toolbar \{\s*display: contents;/.test(phoneBlock(css)));
});

test('the insight card is wrapped, so the phone can move it as one block', () => {
  assert.ok(view.includes('styles.summary'), 'the card sits in a summary block');
});
