import type { ReactNode } from 'react';
import styles from './ui.module.css';

export type Tone = 'neutral' | 'primary' | 'success' | 'warning' | 'error';

const toneClass: Record<Tone, string> = {
  neutral: styles.pillNeutral,
  primary: styles.pillPrimary,
  success: styles.pillSuccess,
  warning: styles.pillWarning,
  error: styles.pillError,
};

export function Pill({ tone = 'neutral', children }: { tone?: Tone; children: ReactNode }) {
  return <span className={`${styles.pill} ${toneClass[tone]}`}>{children}</span>;
}
