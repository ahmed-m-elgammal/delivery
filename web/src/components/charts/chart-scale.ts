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

/** The three gridline values, bottom to top: zero, the middle, the top. */
export function gridValues(max: number): number[] {
  const safe = Number.isFinite(max) && max > 0 ? max : 1;
  return [0, safe / 2, safe];
}

/**
 * How many points a series can carry before a tap target per point stops
 * fitting. Past this the points get no buttons at all: at 390 a 30-point
 * series spaces them about 9px apart, so a tap reads out the neighbour.
 */
export const perPointLimit = 12;

/** What one point covers. A chart plots days unless its caller says hours. */
export type SeriesUnit = 'day' | 'hour';

export interface SeriesSummary {
  /** First value in the series. */
  from: number;
  /** Last value in the series. */
  to: number;
  /** How many points the series has, which is how many days the chart covers. */
  count: number;
  /** Percent change from the first value to the last, or null when there is nothing to compare. */
  change: number | null;
}

/** What the series says in words: where it started, where it ended, over how long. */
export function seriesSummary(values: number[]): SeriesSummary | null {
  if (values.length === 0) return null;
  const from = values[0] as number;
  const to = values[values.length - 1] as number;
  return { from, to, count: values.length, change: deltaPercent(to, from) };
}

/**
 * Where the busiest point sits. A day of demand is a profile, not a trend: its
 * ends are quiet by construction, so the peak is what the shape is about. Ties
 * go to the first, and an empty series has no peak.
 */
export function peakIndex(values: number[]): number {
  if (values.length === 0) return -1;
  let best = 0;
  for (let index = 1; index < values.length; index += 1) {
    if ((values[index] as number) > (values[best] as number)) best = index;
  }
  return best;
}

/**
 * Which form of the sentence a span takes. Arabic counts in four: one, two,
 * three to ten, and eleven and up, for days and for hours alike. English
 * shares one wording above two.
 */
export type SummaryKey =
  | 'admin.charts.summaryOne'
  | 'admin.charts.summaryTwo'
  | 'admin.charts.summaryFew'
  | 'admin.charts.summaryMany';

export function summaryKey(count: number): SummaryKey {
  if (count <= 1) return 'admin.charts.summaryOne';
  if (count === 2) return 'admin.charts.summaryTwo';
  if (count <= 10) return 'admin.charts.summaryFew';
  return 'admin.charts.summaryMany';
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

/** Indexes of points that stand alone: a value with a zero on both sides, so
 *  the line only touches them at a point. The chart draws a dot there, and one
 *  order in an otherwise empty hour reads as "one, here" instead of a spike. */
export function loneIndexes(values: number[]): number[] {
  return values.reduce<number[]>((found, value, index) => {
    if (value === 0) return found;
    const before = values[index - 1] ?? 0;
    const after = values[index + 1] ?? 0;
    if (before === 0 && after === 0) found.push(index);
    return found;
  }, []);
}
