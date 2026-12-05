import assert from 'node:assert/strict';
import { test } from 'node:test';
import { loneIndexes, plotPoints, plotPointsAt } from '../src/components/charts/chart-scale.ts';

test('a position places a point by where it sits in the domain', () => {
  const points = plotPointsAt([0, 10, 0], [0, 0.5, 1], 10, 100, 100, 10);
  assert.equal(points.length, 3);
  assert.equal(points[0].x, 10);
  assert.equal(points[1].x, 50);
  assert.equal(points[2].x, 90);
  assert.equal(points[0].y, 90);
  assert.equal(points[1].y, 10);
});

test('a quiet stretch keeps its width instead of collapsing to a step', () => {
  // hours 0, 1 and 7: the gap from 1 to 7 must be six times the gap from 0 to 1
  const points = plotPointsAt([5, 5, 5], [0, 1 / 7, 1], 10, 80, 100, 0);
  const firstGap = points[1].x - points[0].x;
  const secondGap = points[2].x - points[1].x;
  assert.ok(Math.abs(secondGap - firstGap * 6) < 0.001, `${secondGap} should be six times ${firstGap}`);
});

test('even spacing is still what you get without positions', () => {
  const points = plotPoints([1, 2, 3], 3, 100, 100, 10);
  assert.deepEqual(points.map((point) => point.x), [10, 50, 90]);
});

test('a lone order between two empty hours is marked', () => {
  assert.deepEqual(loneIndexes([0, 0, 1, 0, 0]), [2]);
});

test('a run of busy hours is not marked at either end', () => {
  assert.deepEqual(loneIndexes([0, 3, 3, 0]), []);
});

test('a lone hour at either end of the day is marked', () => {
  assert.deepEqual(loneIndexes([2, 0, 0, 5]), [0, 3]);
});

test('a series with nothing in it marks nothing', () => {
  assert.deepEqual(loneIndexes([0, 0, 0]), []);
});
