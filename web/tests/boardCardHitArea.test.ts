// The board card opens from anywhere, and from the keyboard.
//
// The card used to be an article with an onClick, which is a control only a
// mouse can find. It is now an article with no handler, and the Details button
// is the control, with an empty pseudo-element stretched over the card so a tap
// anywhere still opens the order. That stretch is the whole reason the card
// keeps working, so it is pinned here: delete either rule and the card silently
// stops opening on a tap while every other test stays green.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';

const css = readFileSync('src/features/admin-board/presentation/components/board-card.module.css', 'utf8');

/** The declarations inside one rule, whatever whitespace the file uses. */
function block(selector: string): string {
  const start = css.indexOf(`${selector} {`);
  assert.notEqual(start, -1, `${selector} is not in the stylesheet`);
  const end = css.indexOf('}', start);
  return css.slice(start, end);
}

test('the card is the positioning context the hit area is laid out against', () => {
  assert.match(block('.card'), /position:\s*relative/);
});

test('the Details button covers the whole card, so a tap anywhere opens the order', () => {
  const after = block('.details::after');
  assert.match(after, /position:\s*absolute/);
  // the content property is what generates the pseudo-element at all: without
  // it there is no ::after and the card stops opening, whatever else the rule says
  assert.match(after, /content:\s*(''|"")/);
  // anchored to all four sides. `inset: 0 auto auto 0` would be a 0x0 box in the
  // corner, which the looser match above happily accepted
  assert.match(after, /inset:\s*0\s*;/);
});
