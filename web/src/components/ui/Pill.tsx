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

export function Pill({
  tone = 'neutral',
  dot = false,
  children,
}: {
  tone?: Tone;
  /** A status reads as a state, not a label: the dot carries the colour so a
   *  reader who cannot see it still has the word. */
  dot?: boolean;
  children: ReactNode;
}) {
  const className = [styles.pill, toneClass[tone], dot ? styles.pillDot : ''].filter(Boolean).join(' ');
  return <span className={className}>{children}</span>;
}
