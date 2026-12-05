// The stale banner is a warning, not an error. The rows under it are readable and
// only their age is in doubt, so it must not take the error fill: a red banner over
// a working list reads as a failed screen. The pair it does take is the design
// system's own warning container, declared and contrast-checked.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';

const css = readFileSync(new URL('../src/components/ui/app-stale-banner.module.css', import.meta.url), 'utf8');

test('the stale banner takes the warning container pair, not the error one', () => {
  assert.match(css, /background:\s*var\(--color-warning-soft\)/);
  assert.match(css, /color:\s*var\(--color-on-warning-soft\)/);
  assert.doesNotMatch(css, /--color-error-soft|--color-on-error-soft/);
});

test('that pair is declared in the token set and held to 4.5:1', () => {
  const tokens = JSON.parse(
    readFileSync(new URL('../../docs/design/tokens.json', import.meta.url), 'utf8'),
  ) as { pairs: { fg: string; bg: string; min: number }[] };
  const pair = tokens.pairs.find((entry) => entry.fg === 'onWarningSoft' && entry.bg === 'warningSoft');
  assert.ok(pair, 'onWarningSoft on warningSoft is not a declared pair');
  assert.ok(pair.min >= 4.5, `declared at ${pair.min}:1`);
});
