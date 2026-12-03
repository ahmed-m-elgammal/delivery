import styles from './ui.module.css';

export function Avatar({ initial, label }: { initial: string; label: string }) {
  return (
    <span className={styles.avatar} title={label} aria-label={label} role="img">
      {initial}
    </span>
  );
}
