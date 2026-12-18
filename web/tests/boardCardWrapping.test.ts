// The live board card at the column floor, where seven columns cannot give a
// card more than the minimum. Each of these pieces used to break inside itself:
// the age of the order ("14 min" / "ago"), its code at the hyphen ("MK-" /
// "000007"), the money between the amount and its unit, and an Arabic status
// name mid-name. A broken code is a wrong reference and a broken age is an
// ambiguous one, so the pieces are pinned here. They are CSS declarations, not
// markup, so this reads the stylesheets the way bidiIsolation reads components.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';
import { createElement } from 'react';
import './harness/register.mjs';

const { renderToStaticMarkup } = await import('react-dom/server');
const { LocaleProvider } = await import('@/i18n');
const { PriceLabel } = await import('@/components/ui/PriceLabel');

/** One rule's declarations, with comments removed so a note cannot satisfy a check. */
function rule(css: string, selector: string): string {
  const bare = css.replace(/\/\*[\s\S]*?\*\//g, '');
  const start = bare.indexOf(`${selector} {`);
  assert.notEqual(start, -1, `${selector} is still in the stylesheet`);
  return bare.slice(start, bare.indexOf('}', start));
}

const cardCss = readFileSync(
  new URL('../src/features/admin-board/presentation/components/board-card.module.css', import.meta.url),
  'utf8',
);
const boardCss = readFileSync(
  new URL('../src/features/admin-board/presentation/components/board.module.css', import.meta.url),
  'utf8',
);

test('the card head wraps as whole pieces instead of breaking the age and the code', () => {
  assert.match(rule(cardCss, '.head'), /flex-wrap:\s*wrap/);
  assert.match(rule(cardCss, '.elapsed'), /white-space:\s*nowrap/);
  assert.match(rule(cardCss, '.code'), /white-space:\s*nowrap/);
  // never an ellipsis on the code: half a reference is worse than a wrapped one
  assert.doesNotMatch(rule(cardCss, '.code'), /text-overflow/);
});

test('the column header wraps, so an Arabic status name is never broken mid-name', () => {
  assert.match(rule(boardCss, '.columnHeader'), /flex-wrap:\s*wrap/);
  assert.match(rule(boardCss, '.columnTitle'), /white-space:\s*nowrap/);
});

test('a money figure never splits between the amount and its unit', () => {
  const html = renderToStaticMarkup(
    createElement(LocaleProvider, {
      initialLocale: 'en',
      children: createElement(PriceLabel, { piasters: 123_450 }),
    }),
  );
  assert.match(html, /white-space:nowrap/);
  assert.match(html, /1,234\.50/);
});
