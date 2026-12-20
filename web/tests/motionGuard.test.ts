// Two things the console's motion has to keep: a transition that moves
// something moves it on the compositor, and a screen that fades in can be left
// alone by the person who asked their system for less motion.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { readFileSync, readdirSync, statSync } from 'node:fs';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';

const SRC = fileURLToPath(new URL('../src/', import.meta.url));

function cssFiles(dir: string): string[] {
  return readdirSync(dir).flatMap((name) => {
    const path = join(dir, name);
    if (statSync(path).isDirectory()) return cssFiles(path);
    return path.endsWith('.css') ? [path] : [];
  });
}

// Width, height, position and spacing: the properties the browser lays out
// again for on every frame of a transition.
const LAYOUT =
  /(?:^|[\s,])(?:width|height|block-size|inline-size|top|left|right|bottom|margin(?:-[a-z-]+)*|padding(?:-[a-z-]+)*|inset(?:-[a-z-]+)*|gap|grid-template-(?:rows|columns))(?=[\s,:]|$)/;

test('no transition animates a property that lays the page out again', () => {
  const offenders = cssFiles(SRC).flatMap((file) =>
    [...readFileSync(file, 'utf8').matchAll(/transition\s*:\s*([^;}]*)/g)]
      .map((match) => (match[1] as string).trim())
      .filter((value) => value !== 'none' && LAYOUT.test(value))
      .map((value) => `${file.replace(SRC, '')}: transition: ${value}`),
  );
  assert.deepEqual(offenders, []);
});

test('an animation declared with a name is guarded where it is declared', () => {
  const unguarded = cssFiles(SRC)
    .filter((file) => {
      const css = readFileSync(file, 'utf8');
      return /@keyframes/.test(css) && !/prefers-reduced-motion/.test(css);
    })
    .map((file) => file.replace(SRC, ''));
  assert.deepEqual(unguarded, []);
});

test('the one rule every transition in the app relies on is still there', () => {
  const base = readFileSync(join(SRC, 'theme/base.css'), 'utf8');
  const guard = base.match(/@media \(prefers-reduced-motion: reduce\) \{([\s\S]*?)\n\}/);
  assert.ok(guard, 'theme/base.css keeps the app-wide reduced-motion rule');
  assert.match(guard[1] as string, /transition-duration: 1ms !important/);
  assert.match(guard[1] as string, /animation-duration: 1ms !important/);
});
