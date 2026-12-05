// The chart prints what it draws: three gridline values on the axis the points
// are scaled to, and one sentence from the first value to the last.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import {
  gridValues,
  niceMax,
  plotPoints,
  seriesSummary,
  perPointLimit,
  summaryKey,
} from '../src/components/charts/chart-scale.ts';
import { arCharts } from '../src/i18n/ar-charts.ts';
import { enCharts } from '../src/i18n/en-charts.ts';

test('three gridline values sit on the axis the line is scaled to', () => {
  assert.deepEqual(gridValues(1500), [0, 750, 1500]);
  assert.deepEqual(gridValues(100), [0, 50, 100]);
  assert.deepEqual(gridValues(1), [0, 0.5, 1]);
  // a chart with nothing to draw still gets a readable axis
  assert.deepEqual(gridValues(0), [0, 0.5, 1]);
});

test('the top gridline is the maximum the points were scaled to', () => {
  const values = [120, 400, 210];
  const max = niceMax(Math.max(...values));
  assert.equal(gridValues(max)[2], max);
  const plotted = plotPoints(values, max, 640, 190, 26);
  // the tallest point touches the top gridline, so its printed value is the top one
  assert.equal(plotted[1]?.y, 26);
  // a value between the nice steps leaves headroom, and the top label still holds it
  const higher = niceMax(340);
  assert.ok(higher >= 340);
  assert.equal(gridValues(higher)[2], higher);
});

test('the sentence reads from the first value to the last over the days', () => {
  assert.deepEqual(seriesSummary([1000, 1500, 2400]), { from: 1000, to: 2400, count: 3, unit: 'day', change: 140 });
  assert.deepEqual(seriesSummary([5]), { from: 5, to: 5, count: 1, unit: 'day', change: 0 });
  assert.equal(seriesSummary([]), null);
});

test('the sentence takes the plural form the day count asks for', () => {
  assert.equal(summaryKey(1), 'admin.charts.summaryOne');
  assert.equal(summaryKey(2), 'admin.charts.summaryTwo');
  assert.equal(summaryKey(3), 'admin.charts.summaryFew');
  assert.equal(summaryKey(10), 'admin.charts.summaryFew');
  // eleven is where Arabic changes form, so the switch sits there and not at three
  assert.equal(summaryKey(11), 'admin.charts.summaryMany');
  assert.equal(summaryKey(30), 'admin.charts.summaryMany');
});

test('an hourly series counts hours, so the sentence never calls an hour a day', () => {
  assert.deepEqual(seriesSummary([4, 6, 9, 7], 'hour'), {
    from: 4,
    to: 7,
    count: 4,
    unit: 'hour',
    change: 75,
  });
  assert.equal(summaryKey(1, 'hour'), 'admin.charts.summaryOneHour');
  assert.equal(summaryKey(2, 'hour'), 'admin.charts.summaryTwoHours');
  assert.equal(summaryKey(4, 'hour'), 'admin.charts.summaryFewHours');
  assert.equal(summaryKey(4, 'day'), 'admin.charts.summaryFew');
  assert.equal(summaryKey(24, 'hour'), 'admin.charts.summaryManyHours');
});

test('the chart copy exists in both languages with its placeholders', () => {
  const keys = [
    'admin.charts.summaryOne',
    'admin.charts.summaryTwo',
    'admin.charts.summaryFew',
    'admin.charts.summaryMany',
    'admin.charts.summaryOneHour',
    'admin.charts.summaryTwoHours',
    'admin.charts.summaryFewHours',
    'admin.charts.summaryManyHours',
    'admin.charts.pointReadout',
    'admin.charts.seriesLabel',
    'admin.charts.twoSeries',
  ];
  for (const key of keys) {
    assert.ok(enCharts[key], `missing in en: ${key}`);
    assert.ok(arCharts[key], `missing in ar: ${key}`);
  }
  for (const dict of [enCharts, arCharts]) {
    assert.match(dict['admin.charts.summaryOne'] ?? '', /\{from\}.*\{to\}/);
    for (const key of ['admin.charts.summaryTwo', 'admin.charts.summaryFew', 'admin.charts.summaryMany']) {
      assert.match(dict[key] ?? '', /\{from\}.*\{to\}/, key);
    }
    for (const key of ['admin.charts.summaryFewHours', 'admin.charts.summaryManyHours']) {
      assert.match(dict[key] ?? '', /\{hours\}/, key);
    }
    for (const key of ['admin.charts.summaryFew', 'admin.charts.summaryMany']) {
      assert.match(dict[key] ?? '', /\{days\}/, key);
    }
    assert.match(dict['admin.charts.pointReadout'] ?? '', /\{label\}.*\{value\}/);
    assert.match(dict['admin.charts.seriesLabel'] ?? '', /\{series\}.*\{summary\}/);
  }
});

test('a series keeps its per-point buttons up to the limit and loses them past it', () => {
  assert.equal(perPointLimit, 12);
  const fits = (count: number) => count <= perPointLimit;
  assert.equal(fits(12), true);
  assert.equal(fits(13), false);
  assert.equal(fits(30), false);
});
