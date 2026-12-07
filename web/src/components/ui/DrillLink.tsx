'use client';

import type { ReactNode } from 'react';
import styles from './ui.module.css';

/**
 * A figure that opens the rows behind it, in another screen. A plain link, not
 * the router: the admin pages are a static export, so the destination is a
 * whole page either way. It carries the same number the cell shows, so the
 * reader can check the list against it.
 */
export function DrillLink({ href, children }: { href: string; children: ReactNode }) {
  return (
    <a href={href} className={styles.drill}>
      {children}
    </a>
  );
}
