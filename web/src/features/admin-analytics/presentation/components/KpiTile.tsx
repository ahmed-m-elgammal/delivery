import type { ReactNode } from 'react';
import styles from './analytics.module.css';

/** One headline figure with an optional change badge and a line of context. */
export function KpiTile({
  label,
  value,
  hint,
  delta,
}: {
  label: string;
  value: ReactNode;
  hint?: ReactNode;
  delta?: ReactNode;
}) {
  return (
    <div className={styles.tile}>
      <span className={styles.tileLabel}>{label}</span>
      <span className={styles.tileValue}>{value}</span>
      {delta ? <span className={styles.tileDelta}>{delta}</span> : null}
      {hint ? <span className={styles.tileHint}>{hint}</span> : null}
    </div>
  );
}
