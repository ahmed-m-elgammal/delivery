'use client';

import type { ButtonHTMLAttributes, ReactNode } from 'react';
import styles from './ui.module.css';

/**
 * One icon, one accessible name, a 48px target: the control a header uses for
 * something that opens over the page. `on` marks a control that is currently
 * switched on, and carries the state as a word too, never colour alone.
 */
export function IconButton({
  children,
  on = false,
  className,
  ...rest
}: ButtonHTMLAttributes<HTMLButtonElement> & { children: ReactNode; on?: boolean }) {
  const merged = [styles.iconButton, on ? styles.iconButtonOn : '', className ?? '']
    .filter(Boolean)
    .join(' ');
  return (
    <button type="button" {...rest} className={merged}>
      {children}
    </button>
  );
}
