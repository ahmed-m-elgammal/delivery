import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';

const board = readFileSync(
  new URL('../src/features/orders/presentation/components/orders.module.css', import.meta.url),
  'utf8',
);
const topBar = readFileSync(
  new URL('../src/features/session/presentation/components/vendor-top-bar.module.css', import.meta.url),
  'utf8',
);

/** The declarations of the first rule that mentions this selector, comma lists included. */
function ruleBody(css: string, selector: string): string {
  const start = css.indexOf(selector);
  assert.notEqual(start, -1, `${selector} has no rule`);
  const brace = css.indexOf('{', start);
  assert.notEqual(brace, -1, `${selector} has no block`);
  return css.slice(start, css.indexOf('}', brace));
}

/** Everything from the phone media block down, where the phone overrides live. */
function phoneBlock(css: string): string {
  const at = css.lastIndexOf('@media (max-width: 719px)');
  assert.notEqual(at, -1, 'no phone block');
  return css.slice(at);
}

function orderOf(selector: string): number {
  const match = /order:\s*(\d+)/.exec(ruleBody(board, selector));
  assert.ok(match, `${selector} sets no order`);
  return Number(match[1]);
}

test('the phone board paints the orders before the summary', () => {
  assert.ok(board.includes('@media (max-width: 719px)'));
  const boardOrder = orderOf('.page > .board');
  const summaryOrder = orderOf('.page > .summary');
  assert.ok(boardOrder < summaryOrder, 'the board comes first on a phone');
  assert.ok(orderOf('.page > .alert') < boardOrder, 'the stuck-order line stays above the board');
  assert.ok(orderOf('.page > .subtitle') < boardOrder, 'the one-line explanation stays on top');
});

test('the summary is one block, so it can move as one', () => {
  const summary = ruleBody(board, '.summary');
  assert.ok(summary.includes('display: flex'));
  assert.ok(summary.includes('flex-direction: column'));
});

test('the phone alert is one tight line', () => {
  assert.ok(ruleBody(phoneBlock(board), '.alertSubtitle').includes('display: none'));
});

test('the phone vendor header drops to a title row and an icon row', () => {
  assert.ok(topBar.includes('@media (max-width: 719px)'));
  const phone = phoneBlock(topBar);
  assert.ok(ruleBody(phone, '.iconButton span').includes('display: none'));
  assert.ok(ruleBody(phone, '.iconButton').includes('width: var(--icon-button-size)'));
  assert.ok(ruleBody(phoneBlock(topBar), '.title').includes('font-size'));
});
