import assert from 'node:assert/strict';
import { test } from 'node:test';
import {
  areaPath,
  barPercent,
  deltaPercent,
  linePath,
  niceMax,
  plotPoints,
} from '../src/components/charts/chart-scale.ts';
import { compareWindows } from '../src/features/admin-growth/domain/trend-compare.ts';

test('the axis maximum rounds up to a readable number', () => {
  assert.equal(niceMax(0), 1);
  assert.equal(niceMax(-5), 1);
  assert.equal(niceMax(1), 1);
  assert.equal(niceMax(9), 10);
  assert.equal(niceMax(23), 25);
  assert.equal(niceMax(1400), 1500);
  assert.equal(niceMax(30), 30);
  assert.equal(niceMax(31), 40);
  assert.equal(niceMax(0.4), 0.4);
});

test('points run from the start edge to the end edge inside the inset', () => {
  const points = plotPoints([0, 50, 100], 100, 100, 50, 5);
  assert.equal(points.length, 3);
  assert.equal(points[0]?.x, 5);
  assert.equal(points[2]?.x, 95);
  assert.equal(points[0]?.y, 45);
  assert.equal(points[2]?.y, 5);
});

test('a single point sits in the middle instead of dividing by zero', () => {
  const points = plotPoints([7], 10, 100, 50, 5);
  assert.equal(points.length, 1);
  assert.equal(points[0]?.x, 50);
});

test('no points means nothing to draw', () => {
  assert.equal(linePath([]), '');
  assert.equal(areaPath([], 40), '');
  assert.deepEqual(plotPoints([], 10, 100, 50, 5), []);
});

test('the area closes back down to the baseline', () => {
  const points = plotPoints([10, 20], 20, 100, 50, 5);
  const path = areaPath(points, 45);
  assert.ok(path.startsWith('M'));
  assert.ok(path.endsWith('Z'));
  assert.ok(path.includes('L95 45'));
});

test('a change needs something to change from', () => {
  assert.equal(deltaPercent(120, 100), 20);
  assert.equal(deltaPercent(80, 100), -20);
  assert.equal(deltaPercent(5, 0), null);
  assert.equal(deltaPercent(0, 0), null);
});

test('a bar never spills past its track', () => {
  assert.equal(barPercent(50, 100), 50);
  assert.equal(barPercent(150, 100), 100);
  assert.equal(barPercent(-5, 100), 0);
  assert.equal(barPercent(5, 0), 0);
});

function days(values: number[]) {
  return values.map((orders, index) => ({ day: `2026-11-${index + 1}`, orders }));
}

test('the last week is compared with the week before it', () => {
  // newest first: seven days of 10, then seven days of 5
  const rows = days([...Array(7).fill(10), ...Array(7).fill(5)]);
  const compare = compareWindows(rows, (row) => row.orders, 7);
  assert.ok(compare);
  assert.equal(compare.current, 70);
  assert.equal(compare.previous, 35);
  assert.equal(compare.change, 100);
});

test('a mean comparison divides by the days it compared', () => {
  const rows = days([...Array(7).fill(30), ...Array(7).fill(20)]);
  const compare = compareWindows(rows, (row) => row.orders, 7, 'mean');
  assert.ok(compare);
  assert.equal(compare.current, 30);
  assert.equal(compare.previous, 20);
  assert.equal(compare.change, 50);
});

test('a short window invents no comparison', () => {
  assert.equal(compareWindows(days([1, 2, 3, 4, 5, 6, 7]), (row) => row.orders, 7), null);
  assert.equal(compareWindows(days([]), (row) => row.orders, 7), null);
});

test('a zero earlier window has no percentage', () => {
  const rows = days([...Array(7).fill(4), ...Array(7).fill(0)]);
  const compare = compareWindows(rows, (row) => row.orders, 7);
  assert.ok(compare);
  assert.equal(compare.change, null);
});
