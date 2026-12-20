// A chart dot is a mark, not a letter. In a chart that draws no button per
// point the dot is a bare span, and a span keeps no width, height or radius of
// its own: what reached the screen was its white ring, a small square sitting a
// few pixels off the line. That is decided in the stylesheet, so that is where
// the guard sits - the render harness draws markup without CSS, and the unit
// suite has no browser in it.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { readFileSync } from 'node:fs';

const css = readFileSync(new URL('../src/components/charts/charts.module.css', import.meta.url), 'utf8');

/** Every declaration block whose selector matches, in file order. */
const blocks = (selector: string) =>
  [...css.matchAll(new RegExp(`${selector}\\s*\\{([^}]*)\\}`, 'g'))].map((match) => match[1] as string);

test('a dot is a box of its own, so a chart without buttons still draws one', () => {
  const dots = blocks('\\.pointDot');
  assert.ok(dots.length > 0, '.pointDot is declared');
  assert.ok(dots.some((body) => /display:\s*block/.test(body)), '.pointDot is not left inline');
});

test('a dot with no button around it centres itself on its point', () => {
  const bare = blocks('\\.point\\s*>\\s*\\.pointDot');
  assert.equal(bare.length, 1, 'the bare dot has its own rule');
  const body = bare[0] as string;
  assert.match(body, /inset-inline-start:\s*0/);
  assert.match(body, /inset-block-start:\s*0/);
  // half its own size on both axes, by margin rather than by transform: a
  // margin follows the direction, while a transform would push the dot the
  // wrong way in Arabic, where a block child starts from the right of its point
  assert.match(body, /margin-inline-start:\s*calc\(var\(--space-sm\)\s*\/\s*-2\)/);
  assert.match(body, /margin-block-start:\s*calc\(var\(--space-sm\)\s*\/\s*-2\)/);
});
