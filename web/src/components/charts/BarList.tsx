'use client';

// Ranked horizontal bars: one row per item, the bar width against the largest
// value, and the value itself at the end of the row. HTML, not SVG, so it
// mirrors in RTL on its own and the numbers stay selectable text.
import { BidiText } from '@/components/ui/BidiText';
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
  // A ranking needs a leader: the largest row is the one that carries the
  // accent, the rest are neutral steps (Ali, 15 Dec). No leader when there is
  // nothing to rank.
  const leadId = max > 0 ? items.find((item) => item.value === max)?.id : undefined;
  // Rank follows the order the rows are rendered in, not a sorted copy: the
  // colour has to match the row the reader sees. Three steps below the leader,
  // each lighter than the one above it.
  const rank = (index: number) => Math.min(index, 3);

  return (
    <ul className={styles.bars}>
      {items.map((item) => (
        <li
          key={item.id}
          className={styles.barRow}
          data-lead={item.id === leadId ? 'true' : undefined}
          data-rank={rank(items.indexOf(item))}
        >
          <span className={styles.barLabel} title={item.label}>
            {item.label}
          </span>
          <span className={styles.barTrack}>
            <span className={styles.barFill} style={{ width: `${barPercent(item.value, max)}%` }} />
          </span>
          <span className={styles.barValue}>{formatValue(item.value)}</span>
          {item.note ? <BidiText className={styles.barNote}>{item.note}</BidiText> : null}
        </li>
      ))}
    </ul>
  );
}
