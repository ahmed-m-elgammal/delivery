// The chart draws right to left in Arabic: the drawing is mirrored, and the
// dots, tooltips and dates are placed from their inline start so they land
// under the same point either way. The share is the data's, never the
// direction's: mirror it here as well and every dot moves to the other side of
// its own line, which is what a physical `left` in the overlay invites.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { createElement } from 'react';
import './harness/register.mjs';

const { renderToStaticMarkup } = await import('react-dom/server');
const { LocaleProvider } = await import('@/i18n');
const { AreaChart } = await import('@/components/charts/AreaChart');

const values = [4, 9, 3, 0, 12, 7, 5];

function markup(locale: 'ar' | 'en'): string {
  const points = values.map((value, index) => ({ label: `d${index}`, value }));
  return renderToStaticMarkup(
    createElement(LocaleProvider, {
      initialLocale: locale,
      children: createElement(AreaChart, { points, formatValue: String, primaryName: 'Orders' }),
    }),
  );
}

const shares = (html: string) =>
  [...html.matchAll(/inset-inline-start:([\d.]+%)/g)].map((match) => match[1]);

test('no overlay is placed with a physical side, in either language', () => {
  for (const locale of ['ar', 'en'] as const) {
    const html = markup(locale);
    assert.doesNotMatch(html, /style="[^"]*\b(?:left|right|top|bottom)\s*:/, locale);
    assert.match(html, /inset-inline-start:/, locale);
    assert.match(html, /inset-block-start:/, locale);
  }
});

test('a point keeps the same share in both languages, and the page mirrors it', () => {
  const en = shares(markup('en'));
  assert.ok(en.length >= values.length, 'every point carries a share');
  assert.deepEqual(shares(markup('ar')), en);
});

test('a date at the far end hangs off that edge and grows inward, in both', () => {
  for (const locale of ['ar', 'en'] as const) {
    const html = markup(locale);
    const labels = [...html.matchAll(/<span class="axisLabel" data-edge="(\w+)" style="([^"]*)"/g)];
    assert.equal(labels.length, 4, locale);
    for (const [, edge, style] of labels) {
      // the two ends are anchored by the edge they sit on, so neither hangs off
      // the chart; the middle one is centred by a rule the stylesheet holds
      if (edge === 'end') assert.match(style as string, /inset-inline-end:/, locale);
      else assert.match(style as string, /inset-inline-start:/, locale);
      assert.doesNotMatch(style as string, /\b(?:left|right)\s*:/, locale);
    }
  }
});
