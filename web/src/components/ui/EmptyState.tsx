import type { ReactNode } from 'react';
import styles from './ui.module.css';

export function EmptyState({
  title,
  hint,
  icon,
}: {
  title: string;
  hint?: string;
  icon?: ReactNode;
}) {
  return (
    <div className={styles.emptyState}>
      {icon}
      <span className={styles.emptyTitle}>{title}</span>
      {hint ? <span>{hint}</span> : null}
    </div>
  );
}
