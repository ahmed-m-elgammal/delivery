'use client';

// Ranked horizontal bars: one row per item, the bar width against the largest
// value, and the value itself at the end of the row. HTML, not SVG, so it
// mirrors in RTL on its own and the numbers stay selectable text.
import { barPercent } from './chart-scale';
import styles from './charts.module.css';

export interface BarItem {
  id: string;
  label: string;
  value: number;
  /** A second measure shown after the value, already formatted. */
  note?: string;
}

export function BarList({
  items,
  formatValue,
  emptyLabel,
}: {
  items: BarItem[];
  formatValue: (value: number) => string;
  emptyLabel: string;
}) {
  if (items.length === 0) {
    return <p className={styles.empty}>{emptyLabel}</p>;
  }
  const max = Math.max(...items.map((item) => item.value), 0);

  return (
    <ul className={styles.bars}>
      {items.map((item) => (
        <li key={item.id} className={styles.barRow}>
          <span className={styles.barLabel} title={item.label}>
            {item.label}
          </span>
          <span className={styles.barTrack}>
            <span className={styles.barFill} style={{ width: `${barPercent(item.value, max)}%` }} />
          </span>
          <span className={styles.barValue}>{formatValue(item.value)}</span>
          {item.note ? <span className={styles.barNote}>{item.note}</span> : null}
        </li>
      ))}
    </ul>
  );
}
