// A chart dot sits on its point, which means its box and the drawing's box must
// measure the same.
//
// They did not: the SVG was an inline box, so .drawing carried a descender's
// worth of space under it - 326.4 px against the drawing's 320 - and the dot
// list, absolutely positioned to .drawing, took its percentages against the
// taller box. Every dot hung below its point, 0.9 px at the top of the chart
// rising to 5.5 px at the bottom. It was invisible while a dot had no body; now
// that it has one, it reads as a dot hanging under the line by its own radius.
//
// jsdom has no layout, so this pins the structure that keeps the two boxes
// equal, and the browser measurement is recorded in the pull request: delete
// `display: block` and the gap comes back on every chart.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';

const css = readFileSync('src/components/charts/charts.module.css', 'utf8');

function block(selector: string): string {
  const start = css.indexOf(`${selector} {`);
  assert.notEqual(start, -1, `${selector} is not in the stylesheet`);
  return css.slice(start, css.indexOf('}', start));
}

test('the drawing is a block, so the box under it is the drawing and nothing more', () => {
  assert.match(block('.chart'), /display:\s*block/);
});

test('the dot lists span the drawing exactly, not a padded or offset box', () => {
  assert.match(block('.drawing'), /position:\s*relative/);
  const points = block('.points');
  assert.match(points, /position:\s*absolute/);
  assert.match(points, /inset:\s*0/);
});
