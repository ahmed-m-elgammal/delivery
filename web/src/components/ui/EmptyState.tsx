import type { ReactNode } from 'react';
import styles from './ui.module.css';

export function EmptyState({
  title,
  hint,
  icon,
  action,
}: {
  title: string;
  hint?: string;
  icon?: ReactNode;
  /** The one next step that makes sense here, when there is one. It is never
   *  the only way to reach something: the nav still gets the admin there. */
  action?: ReactNode;
}) {
  return (
    <div className={styles.emptyState}>
      {icon ? <span className={styles.emptyIcon}>{icon}</span> : null}
      <span className={styles.emptyTitle}>{title}</span>
      {hint ? <span className={styles.emptyHint}>{hint}</span> : null}
      {action ? <div className={styles.emptyAction}>{action}</div> : null}
    </div>
  );
}
