import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';

const board = readFileSync(
  new URL('../src/features/orders/presentation/components/orders.module.css', import.meta.url),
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
  assert.ok(orderOf('.page > .board') < orderOf('.page > .summary'), 'the board comes first');
  assert.ok(orderOf('.page > .subtitle') < orderOf('.page > .board'), 'the one-line explanation stays on top');
});

test('the two numbers a phone needs sit above the board', () => {
  const factsOrder = orderOf('.page > .phoneFacts');
  assert.ok(factsOrder < orderOf('.page > .board'), 'the facts sit above the board');
  assert.ok(factsOrder > orderOf('.page > .subtitle'), 'the one-line explanation stays on top');
  assert.ok(ruleBody(board, '.page > .phoneFacts').includes('display: flex'));
  assert.ok(ruleBody(board, '.phoneFacts').includes('display: none'), 'hidden above the phone breakpoint');
});

test('today\'s sales and the ready count are the two facts it carries', () => {
  const view = readFileSync(
    new URL('../src/features/orders/presentation/components/OrdersBoardView.tsx', import.meta.url),
    'utf8',
  );
  const facts = view.slice(view.indexOf('styles.phoneFacts'));
  const factsBlock = facts.slice(0, facts.indexOf('styles.summary'));
  assert.ok(factsBlock.includes("t('stats.todaySales')"), 'sales keeps its line');
  assert.ok(factsBlock.includes("t('stats.ready')"), 'the ready count gets a line of its own');
  assert.ok(factsBlock.includes('byStatus.ready.length'), 'and it counts the orders standing ready');
  assert.ok(
    view.indexOf('styles.phoneFacts') < view.indexOf('styles.board'),
    'both numbers are painted before the orders',
  );
});

test('the three count tiles leave the phone, because the column heads carry them', () => {
  assert.ok(ruleBody(phoneBlock(board), '.stats').includes('display: none'));
});

test('the summary is one block, so it can move as one', () => {
  const summary = ruleBody(board, '.summary');
  assert.ok(summary.includes('display: flex'));
  assert.ok(summary.includes('flex-direction: column'));
});

test('the board is a single column on a phone', () => {
  const rule = /@media \(max-width: 719px\)[\s\S]*?\.board \{\s*grid-template-columns: minmax\(0, 1fr\)/;
  assert.ok(rule.test(board), 'the phone media block collapses the board to one column');
});
