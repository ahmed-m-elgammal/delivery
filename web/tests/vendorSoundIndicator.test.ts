import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';

const view = readFileSync(
  new URL('../src/features/session/presentation/components/VendorTopBar.tsx', import.meta.url),
  'utf8',
);
const css = readFileSync(
  new URL('../src/features/session/presentation/components/vendor-top-bar.module.css', import.meta.url),
  'utf8',
);

/** Everything from the phone media block down, where the compact overrides live. */
function phoneBlock(source: string): string {
  const at = source.lastIndexOf('@media (max-width: 719px)');
  assert.notEqual(at, -1, 'no phone block');
  return source.slice(at);
}

test('a muted speaker shows on the bar only when sound is off', () => {
  const guard = view.slice(view.indexOf('{!soundEnabled ?'));
  assert.notEqual(guard.indexOf('soundOffChip'), -1, 'the indicator is behind the sound-off guard');
  assert.ok(
    guard.indexOf('soundOffChip') < guard.indexOf(') : null}'),
    'and it is the sound-off branch that renders it',
  );
  assert.ok(guard.includes('aria-label={soundLabel}'), 'it carries the same label the sheet row does');
});

test('the indicator is a phone element, hidden where the sound control itself sits', () => {
  const base = css.slice(0, css.lastIndexOf('@media (max-width: 719px)'));
  assert.ok(/\.soundOffChip \{\s*display: none;/.test(base), 'hidden above the phone breakpoint');
  const phone = phoneBlock(css);
  assert.ok(/\.soundOffChip \{[^}]*display: inline-flex/.test(phone), 'shown on the phone');
  assert.ok(/\.soundOffChip \{[^}]*min-width: var\(--tap-target\)/.test(phone), 'and it is a tap-sized pill');
});

test('the sheet keeps the labelled row, because that is where it is changed', () => {
  assert.ok(view.includes('topbar.menuSoundItem'), 'the sheet row survives');
  const sheetRow = view.slice(view.indexOf('topbar.menuSoundItem'));
  assert.ok(sheetRow.includes('{soundLabel}'), 'and it still prints the state word');
});
