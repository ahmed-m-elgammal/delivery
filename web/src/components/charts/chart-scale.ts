// Chart geometry in one place, so the drawing components stay layout only.
// Everything here is pure: no React, no DOM, easy to test.

export interface PlotPoint {
  x: number;
  y: number;
}

/** The smallest readable maximum that still holds the data. */
export function niceMax(value: number): number {
  if (!Number.isFinite(value) || value <= 0) return 1;
  const magnitude = Math.pow(10, Math.floor(Math.log10(value)));
  const scaled = value / magnitude;
  const steps = [1, 1.2, 1.5, 2, 2.5, 3, 4, 5, 6, 8, 10];
  const step = steps.find((candidate) => scaled <= candidate + 1e-9) ?? 10;
  return step * magnitude;
}

/** Values as points across a box, first value at the start edge. */
export function plotPoints(
  values: number[],
  max: number,
  width: number,
  height: number,
  inset: number,
): PlotPoint[] {
  if (values.length === 0) return [];
  const safeMax = max > 0 ? max : 1;
  const span = Math.max(0, width - inset * 2);
  const usable = Math.max(0, height - inset * 2);
  const stepX = values.length === 1 ? 0 : span / (values.length - 1);
  return values.map((value, index) => ({
    x: inset + (values.length === 1 ? span / 2 : index * stepX),
    y: inset + usable - (Math.max(0, value) / safeMax) * usable,
  }));
}

/** Values placed by their own position in a domain, 0 at the start edge and 1
 *  at the end, so a stretch with no data stays as wide as it really is. */
export function plotPointsAt(
  values: number[],
  positions: number[],
  max: number,
  width: number,
  height: number,
  inset: number,
): PlotPoint[] {
  if (values.length === 0) return [];
  const safeMax = max > 0 ? max : 1;
  const span = Math.max(0, width - inset * 2);
  const usable = Math.max(0, height - inset * 2);
  return values.map((value, index) => {
    const at = Math.min(1, Math.max(0, positions[index] ?? 0));
    return {
      x: inset + at * span,
      y: inset + usable - (Math.max(0, value) / safeMax) * usable,
    };
  });
}

/** The plot split wherever the series has no value, so a quiet stretch is a
 *  break in the line rather than a segment drawn along zero. A run of one point
 *  is still a fact, so the caller draws it as a dot. */
export function plotRuns(points: PlotPoint[], gaps: boolean[]): PlotPoint[][] {
  const out: PlotPoint[][] = [];
  let current: PlotPoint[] = [];
  points.forEach((point, index) => {
    if (gaps[index]) {
      if (current.length > 0) out.push(current);
      current = [];
      return;
    }
    current.push(point);
  });
  if (current.length > 0) out.push(current);
  return out;
}

/** SVG path through the points, or an empty string when there is nothing to draw. */
export function linePath(points: PlotPoint[]): string {
  if (points.length === 0) return '';
  return points
    .map((point, index) => `${index === 0 ? 'M' : 'L'}${round(point.x)} ${round(point.y)}`)
    .join(' ');
}

/** The same line closed down to the baseline, for the filled area under it. */
export function areaPath(points: PlotPoint[], baseline: number): string {
  if (points.length === 0) return '';
  const first = points[0] as PlotPoint;
  const last = points[points.length - 1] as PlotPoint;
  return `${linePath(points)} L${round(last.x)} ${round(baseline)} L${round(first.x)} ${round(baseline)} Z`;
}

/** Change against the value before it. Null when there is nothing to compare with. */
export function deltaPercent(current: number, previous: number): number | null {
  if (!Number.isFinite(current) || !Number.isFinite(previous) || previous === 0) return null;
  return ((current - previous) / Math.abs(previous)) * 100;
}

/** A bar's width as a share of the largest bar, clamped to the track. */
export function barPercent(value: number, max: number): number {
  if (!Number.isFinite(value) || value <= 0) return 0;
  if (!Number.isFinite(max) || max <= 0) return 0;
  return Math.min(100, (value / max) * 100);
}

function round(value: number): number {
  return Math.round(value * 100) / 100;
}
