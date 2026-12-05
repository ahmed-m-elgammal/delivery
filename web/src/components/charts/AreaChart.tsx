'use client';

// A line with the area under it, drawn as inline SVG: no chart dependency and
// no client-side measuring. Two series at most, both scaled to one axis, so a
// second series is only for a measure that shares the unit.
import { useI18n } from '@/i18n';
import { areaPath, linePath, loneIndexes, niceMax, plotPoints, plotPointsAt } from './chart-scale';
import styles from './charts.module.css';

export interface ChartPoint {
  /** Short label on the axis, already formatted for the locale. */
  label: string;
  value: number;
  secondary?: number;
  /** Where the point sits on the axis, in its own units, such as an hour of the
   *  day. Give every point one and the line is spaced by real distance, so a
   *  quiet stretch stays wide instead of shrinking to a step. Omit them all and
   *  the points are spaced evenly. */
  at?: number;
}

const WIDTH = 640;
const HEIGHT = 190;
const INSET = 26;

export function AreaChart({
  points,
  formatValue,
  primaryName,
  secondaryName,
}: {
  points: ChartPoint[];
  /** Kept for the accessible label of the series, not printed in the legend. */
  formatValue: (value: number) => string;
  primaryName: string;
  secondaryName?: string;
}) {
  const { dir } = useI18n();
  // Points arrive oldest first. In Arabic the drawing is mirrored and the axis
  // row lays out the same way, so time runs right to left in both.
  const ordered = points;
  const values = ordered.map((point) => point.value);
  const secondaries = ordered.map((point) => point.secondary ?? 0);
  const hasSecondary = ordered.some((point) => typeof point.secondary === 'number');
  const max = niceMax(Math.max(...values, ...(hasSecondary ? secondaries : [0]), 1));
  const positions = axisPositions(ordered);
  const primary = positions
    ? plotPointsAt(values, positions, max, WIDTH, HEIGHT, INSET)
    : plotPoints(values, max, WIDTH, HEIGHT, INSET);
  const secondary = !hasSecondary
    ? []
    : positions
      ? plotPointsAt(secondaries, positions, max, WIDTH, HEIGHT, INSET)
      : plotPoints(secondaries, max, WIDTH, HEIGHT, INSET);
  // A point with zero on both sides is only touched at one pixel by the line,
  //  so the chart says nothing about it. Mark it, and one order in a dead hour
  //  reads as one order instead of a spike.
  const lone = loneIndexes(values);
  const loneAlt = hasSecondary ? loneIndexes(secondaries) : [];
  const baseline = HEIGHT - INSET;
  const labelEvery = Math.max(1, Math.ceil(ordered.length / 6));

  return (
    <figure className={styles.figure}>
      <svg
        className={`${styles.chart} ${dir === 'rtl' ? styles.chartRtl : ''}`}
        viewBox={`0 0 ${WIDTH} ${HEIGHT}`}
        role="img"
        aria-label={primaryName}
        preserveAspectRatio="none"
      >
        {[0, 0.5, 1].map((share) => (
          <line
            key={share}
            className={styles.grid}
            x1={INSET}
            x2={WIDTH - INSET}
            y1={baseline - share * (HEIGHT - INSET * 2)}
            y2={baseline - share * (HEIGHT - INSET * 2)}
          />
        ))}
        <path className={styles.area} d={areaPath(primary, baseline)} />
        <path className={styles.line} d={linePath(primary)} />
        {hasSecondary ? <path className={styles.lineAlt} d={linePath(secondary)} /> : null}
        {lone.map((index) => (
          <circle
            key={`lone-${index}`}
            className={styles.dot}
            cx={primary[index].x}
            cy={primary[index].y}
            r={2.5}
          />
        ))}
        {loneAlt.map((index) => (
          <circle
            key={`lone-alt-${index}`}
            className={`${styles.dot} ${styles.dotAlt}`}
            cx={secondary[index].x}
            cy={secondary[index].y}
            r={2.5}
          />
        ))}
      </svg>
      {positions ? (
        <div className={`${styles.axisSpread} ${dir === 'rtl' ? styles.axisSpreadRtl : ''}`}>
          {ordered.map((point, index) =>
            index % labelEvery === 0 || index === ordered.length - 1 ? (
              <span
                key={`${point.label}-${index}`}
                className={styles.axisSpreadLabel}
                style={{ insetInlineStart: `${positions[index] * 100}%` }}
              >
                {point.label}
              </span>
            ) : null,
          )}
        </div>
      ) : (
        <div className={styles.axis}>
          {ordered.map((point, index) => (
            <span key={`${point.label}-${index}`} className={styles.axisLabel}>
              {index % labelEvery === 0 || index === ordered.length - 1 ? point.label : ''}
            </span>
          ))}
        </div>
      )}
      <figcaption className={styles.legend}>
        <span className={styles.legendItem}>
          <span className={`${styles.swatch} ${styles.swatchPrimary}`} aria-hidden="true" />
          {primaryName}
        </span>
        {hasSecondary && secondaryName ? (
          <span className={styles.legendItem}>
            <span className={`${styles.swatch} ${styles.swatchAlt}`} aria-hidden="true" />
            {secondaryName}
          </span>
        ) : null}
      </figcaption>
    </figure>
  );
}

/** Each point's share of the axis, or null when the points carry no position
 *  and the caller wants even spacing. */
function axisPositions(points: ChartPoint[]): number[] | null {
  if (points.length === 0) return null;
  const ats = points.map((point) => point.at);
  if (ats.some((at) => typeof at !== 'number')) return null;
  const known = ats as number[];
  const first = Math.min(...known);
  const last = Math.max(...known);
  const span = last - first;
  return known.map((at) => (span === 0 ? 0.5 : (at - first) / span));
}
