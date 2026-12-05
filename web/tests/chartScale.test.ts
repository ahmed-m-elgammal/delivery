import assert from 'node:assert/strict';
import { test } from 'node:test';
import { plotPoints, plotPointsAt, plotRuns } from '../src/components/charts/chart-scale.ts';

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

test('a quiet stretch breaks the line instead of drawing along zero', () => {
  const points = [
    { x: 0, y: 10 },
    { x: 10, y: 20 },
    { x: 20, y: 90 },
    { x: 30, y: 90 },
    { x: 40, y: 30 },
  ];
  const runs = plotRuns(points, [false, false, true, true, false]);
  assert.equal(runs.length, 2);
  assert.deepEqual(runs[0].map((point) => point.x), [0, 10]);
  assert.deepEqual(runs[1].map((point) => point.x), [40]);
});

test('a series with no gaps is one run', () => {
  const points = [
    { x: 0, y: 10 },
    { x: 10, y: 20 },
  ];
  assert.equal(plotRuns(points, [false, false]).length, 1);
  assert.equal(plotRuns(points, [true, true]).length, 0);
});
