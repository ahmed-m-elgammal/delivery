'use client';

// Change against the period before. The colour follows whether the move is
// good for the business, not whether the number went up: a rising refusal cost
// is red, a rising order count is green.
import { useI18n } from '@/i18n';
import styles from './charts.module.css';

export function DeltaBadge({
  change,
  goodWhen,
  formatChange,
  window,
}: {
  /** Percentage change, or null when there is nothing to compare with. */
  change: number | null;
  goodWhen: 'up' | 'down';
  formatChange: (value: number) => string;
  /** What the change is measured against. A percentage with no window says
   *  nothing, so the card names it next to the pill. */
  window?: string;
}) {
  const { t } = useI18n();

  if (change === null) {
    return <span className={`${styles.delta} ${styles.deltaFlat}`}>{t('admin.charts.noCompare')}</span>;
  }
  const rounded = Math.round(change * 10) / 10;
  const flat = rounded === 0;
  const rising = rounded > 0;
  const good = rising === (goodWhen === 'up');
  const tone = flat ? styles.deltaFlat : good ? styles.deltaGood : styles.deltaBad;

  return (
    <>
      <span className={`${styles.delta} ${tone}`}>
        <span aria-hidden="true">{flat ? '–' : rising ? '▲' : '▼'}</span>
        {flat ? t('admin.charts.noChange') : formatChange(Math.abs(rounded))}
      </span>
      {window ? <span className={styles.deltaWindow}>{window}</span> : null}
    </>
  );
}
