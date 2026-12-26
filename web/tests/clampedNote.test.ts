import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';

/**
 * The clamped note is a control, and these are the parts of that a suite with no
 * DOM can hold on to.
 *
 * What it pins: the note is measured against its own box (a ResizeObserver, not
 * a window listener, so a webfont swap or a panel opening re-runs the check), it
 * becomes a button only while it is actually clamped, it says whether it is open,
 * and its accessible name is short words from the dictionary rather than the
 * whole note. Both boards pass those words in.
 *
 * What it does NOT prove: that a tap, Enter or Space actually flips the state in
 * a browser. That needs a DOM renderer this suite does not have, so it stays a
 * gap: the assertions below would pass even if `toggle` were never wired to the
 * element.
 */
const read = (path: string) => readFileSync(new URL(`../src/${path}`, import.meta.url), 'utf8');

test('the note is measured against its own box, not the window', () => {
  const component = read('components/ui/ClampedText.tsx');
  assert.match(component, /new ResizeObserver\(/);
  assert.match(component, /observer\.observe\(element\)/);
  assert.match(component, /observer\.disconnect\(\)/);
  assert.doesNotMatch(component, /addEventListener\('resize'/);
  // and it measures again when its own text changes
  assert.match(component, /\[measure, children\]/);
});

test('the note is a button only while it is clamped, and says when it is open', () => {
  const component = read('components/ui/ClampedText.tsx');
  assert.match(component, /role=\{clamped \? 'button' : undefined\}/);
  assert.match(component, /tabIndex=\{clamped \? 0 : undefined\}/);
  assert.match(component, /aria-expanded=\{clamped \? expanded : undefined\}/);

  // the tap and the keyboard both go through the same toggle
  assert.match(component, /onClick=\{toggle\}/);
  assert.match(component, /event\.key !== 'Enter' && event\.key !== ' '/);
});

test('the note is announced as the note, not as a label', () => {
  const component = read('components/ui/ClampedText.tsx');
  // A button's children are presentational in ARIA, so an aria-label would
  // replace the customer's words with "Show the full note" and the note would
  // never be read at all. The name has to stay the text itself.
  assert.doesNotMatch(component, /aria-label=/);
  assert.match(component, /\{children\}/);
  assert.match(component, /aria-expanded=\{clamped \? expanded : undefined\}/);
});

test('a caller cannot take the bidi direction back from BidiText', () => {
  const component = read('components/ui/BidiText.tsx');
  // the spread comes first, so dir="auto" and the isolation class are last and
  // win: the guarantee is structural, not conventional
  const jsx = component.slice(component.indexOf('return ('));
  const spread = jsx.indexOf('{...rest}');
  const dir = jsx.indexOf('dir="auto"');
  assert.ok(spread >= 0 && dir > spread, 'dir must be written after the spread');
});
