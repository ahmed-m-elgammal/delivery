'use client';

// A line with the area under it, drawn as inline SVG: no chart dependency and
// no client-side measuring. Two series at most, both scaled to one axis, so a
// second series is only for a measure that shares the unit.
//
// The chart says what the line says: three gridline values, the last value in
// the legend and above its point, one sentence from the first value to the
// last, and a button per day that a finger or a keyboard can read out. Every
// piece of text is HTML laid over the drawing, so a stretched drawing never
// stretches a glyph, and the strokes keep one weight through
// vector-effect: non-scaling-stroke.
import { useState } from 'react';
import { useI18n } from '@/i18n';
import { formatCount } from '@/lib/format';
import {
  areaPath,
  gridValues,
  linePath,
  loneIndexes,
  niceMax,
  peakIndex,
  perPointLimit,
  plotPoints,
  plotPointsAt,
  seriesSummary,
  summaryKey,
  type SeriesUnit,
} from './chart-scale';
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
  unit = 'day',
  peakSentence,
  size = 'default',
  readout = 'points',
}: {
  points: ChartPoint[];
  /** How one value reads in words: used for the gridlines, the readouts and the sentence. */
  formatValue: (value: number) => string;
  primaryName: string;
  secondaryName?: string;
  /** What one point covers. A chart plots days unless its caller says hours. */
  unit?: SeriesUnit;
  /** The busiest-hour sentence, written by the caller that owns the wording, so
   *  the chart does not keep a second copy of a sentence the page already has. */
  peakSentence?: (hour: string, count: number) => string;
  /** `main` is the one chart a screen leads with; everything else is smaller. */
  size?: 'default' | 'main';
  /**
   * `points` gives every day a button that reads its value out. `none` draws
   * the dots without a control, for a screen whose figures are already printed
   * under the chart: a button that looks pressable and changes nothing is
   * worse than a dot.
   */
  readout?: 'points' | 'none';
}) {
  const { t, locale, dir } = useI18n();
  const [active, setActive] = useState<number | null>(null);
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
  // Four day labels at most, whatever the span: a 30-day series on a phone has
  // no room for more, and a clipped date reads as a different date.
  const labelEvery = Math.max(1, Math.ceil((ordered.length - 1) / 3));
  // A series this dense has no room for a tap target per point: at 390 a
  // 30-day chart spaces them about 9px apart, so a tap lands on the neighbour
  // and reads out the wrong day. Dense series drop the per-point buttons
  // rather than offer a control that cannot be hit; the sentence, the
  // gridlines and the last value in the legend still say what the line says,
  // and the day values are in the table under Details.
  const perPoint = readout === 'points' && ordered.length <= perPointLimit;
  const grid = gridValues(max);
  const summary = seriesSummary(values);
  // A day of demand is a profile, not a trend: the first and last hours are
  // quiet by construction, so "from X to Y" would read zero on a busy day.
  // An hourly series says its busiest hour instead, and its legend carries the
  // total rather than the last point. A daily series keeps the trend reading.
  const peak = unit === 'hour' ? peakIndex(values) : -1;
  const total = (list: number[]) => list.reduce((sum, value) => sum + value, 0);
  const legendValue =
    values.length === 0
      ? null
      : formatValue(unit === 'hour' ? total(values) : (values[values.length - 1] as number));
  const legendSecondary =
    hasSecondary && secondaries.length > 0
      ? formatValue(unit === 'hour' ? total(secondaries) : (secondaries[secondaries.length - 1] as number))
      : null;
  const sentence =
    unit === 'hour'
      ? peak >= 0
        ? peakSentence
          ? peakSentence(ordered[peak]?.label ?? '', values[peak] as number)
          : null
        : null
      : summary
        ? t(summaryKey(summary.count), {
            from: formatValue(summary.from),
            to: formatValue(summary.to),
            days: formatCount(summary.count, locale),
          })
        : null;
  const seriesName = secondaryName
    ? t('admin.charts.twoSeries', { primary: primaryName, secondary: secondaryName })
    : primaryName;
  const chartLabel = sentence
    ? t('admin.charts.seriesLabel', { series: seriesName, summary: sentence })
    : seriesName;
  // The drawing is mirrored in Arabic and the overlays are not, so an overlay
  // is placed from its inline start: the same share lands under the same point.
  const xShare = (x: number) => (x / WIDTH) * 100;
  const yShare = (y: number) => (y / HEIGHT) * 100;

  return (
    <figure className={size === 'main' ? `${styles.figure} ${styles.figureMain}` : styles.figure}>
      {sentence ? <p className={styles.summary}>{sentence}</p> : null}
      <div className={styles.plot}>
        <div
          className={styles.gridValues}
          aria-hidden="true"
          style={{ paddingBlock: `calc(var(--chart-height) * ${INSET / HEIGHT} - 0.5em)` }}
        >
          {/* gridValues runs bottom to top; the column draws top to bottom */}
          {[...grid].reverse().map((value) => (
            <span key={value} className={styles.gridValue}>
              {formatValue(value)}
            </span>
          ))}
        </div>
        <div className={styles.drawing}>
        <svg
          className={`${styles.chart} ${dir === 'rtl' ? styles.chartRtl : ''}`}
          viewBox={`0 0 ${WIDTH} ${HEIGHT}`}
          role="img"
          aria-label={chartLabel}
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
              vectorEffect="non-scaling-stroke"
            />
          ))}
          <path className={styles.area} d={areaPath(primary, baseline)} vectorEffect="non-scaling-stroke" />
          <path className={styles.line} d={linePath(primary)} vectorEffect="non-scaling-stroke" />
          {hasSecondary ? (
            <path className={styles.lineAlt} d={linePath(secondary)} vectorEffect="non-scaling-stroke" />
          ) : null}
          {/* a point with zero on both sides is only touched at one pixel by
              the line, so the chart says nothing about it: mark it, and one
              order in a dead hour reads as one order instead of a spike */}
          {lone.map((index) => (
            <circle
              key={`lone-${index}`}
              className={styles.dot}
              cx={primary[index]?.x ?? 0}
              cy={primary[index]?.y ?? 0}
              r={2.5}
            />
          ))}
          {loneAlt.map((index) => (
            <circle
              key={`lone-alt-${index}`}
              className={`${styles.dot} ${styles.dotAlt}`}
              cx={secondary[index]?.x ?? 0}
              cy={secondary[index]?.y ?? 0}
              r={2.5}
            />
          ))}
        </svg>
        {readout === 'none' ? (
          <ul className={styles.points} aria-hidden="true">
            {ordered.map((point, index) => {
              const spot = primary[index];
              if (!spot) return null;
              return (
                <li
                  key={`${point.label}-${index}`}
                  className={styles.point}
                  style={{ insetInlineStart: `${xShare(spot.x)}%`, insetBlockStart: `${yShare(spot.y)}%` }}
                >
                  <span className={styles.pointDot} />
                </li>
              );
            })}
          </ul>
        ) : perPoint ? (
        <ul className={styles.points}>
          {ordered.map((point, index) => {
            const spot = primary[index];
            if (!spot) return null;
            return (
              <li
                key={`${point.label}-${index}`}
                className={styles.point}
                data-active={active === index ? 'true' : undefined}
                style={{ insetInlineStart: `${xShare(spot.x)}%`, insetBlockStart: `${yShare(spot.y)}%` }}
              >
                <button
                  type="button"
                  className={styles.pointButton}
                  aria-label={t('admin.charts.pointReadout', {
                    label: point.label,
                    value: formatValue(point.value),
                  })}
                  onFocus={() => setActive(index)}
                  onBlur={() => setActive(null)}
                  onClick={() => setActive(active === index ? null : index)}
                >
                  <span className={styles.pointDot} aria-hidden="true" />
                  <span className={styles.pointValue}>{formatValue(point.value)}</span>
                </button>
              </li>
            );
          })}
        </ul>
        ) : null}
        {/* under the drawing, so each date sits over its own point */}
        <div className={styles.axis}>
          {ordered.map((point, index) => {
            const spot = primary[index];
            if (!spot) return null;
            if (index % labelEvery !== 0 && index !== ordered.length - 1) return null;
            // the points sit inset from the box, so the ends are read off the
            // share rather than assumed to be 0 and 100
            const share = xShare(spot.x);
            // a label at either end hangs off that edge and grows inward, so it
            // is anchored by the edge it sits on rather than by its start
            const edge = share <= 12 ? 'start' : share >= 88 ? 'end' : 'middle';
            return (
              <span
                key={`${point.label}-${index}`}
                className={styles.axisLabel}
                data-edge={edge}
                style={edge === 'end' ? { insetInlineEnd: `${100 - share}%` } : { insetInlineStart: `${share}%` }}
              >
                {point.label}
              </span>
            );
          })}
        </div>
        </div>
      </div>
      {/* The dots are decorative, so the figures they draw live here: a
          screen reader gets one line per day with its date and count, and
          nobody tabs through seven controls that change nothing. Two series
          are named once at the top rather than on all seven lines, so a
          listener hears the order once and then just the numbers. */}
      {readout === 'none' ? (
        <ul
          className="visually-hidden"
          aria-label={unit === 'hour' ? t('admin.charts.pointListHours') : t('admin.charts.pointListDays')}
        >
          {hasSecondary && secondaryName ? (
            <li>{t('admin.charts.pointListOrder', { primary: primaryName, secondary: secondaryName })}</li>
          ) : null}
          {ordered.map((point, index) => (
            <li key={`readout-${point.label}-${index}`}>
              {t('admin.charts.pointReadout', {
                label: point.label,
                value:
                  hasSecondary && secondaryName
                    ? t('admin.charts.pointReadoutPair', {
                        primary: formatValue(point.value),
                        secondary: formatValue(point.secondary ?? 0),
                      })
                    : formatValue(point.value),
              })}
            </li>
          ))}
        </ul>
      ) : null}
      <figcaption className={styles.legend}>
        <span className={styles.legendItem}>
          <span className={`${styles.swatch} ${styles.swatchPrimary}`} aria-hidden="true" />
          {primaryName}
          {legendValue ? <span className={styles.legendValue}>{legendValue}</span> : null}
        </span>
        {hasSecondary && secondaryName ? (
          <span className={styles.legendItem}>
            <span className={`${styles.swatch} ${styles.swatchAlt}`} aria-hidden="true" />
            {secondaryName}
            {legendSecondary ? <span className={styles.legendValue}>{legendSecondary}</span> : null}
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
