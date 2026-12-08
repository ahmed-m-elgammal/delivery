'use client';

import type { ReactNode } from 'react';
import styles from './ui.module.css';

/**
 * A figure that opens the list behind it, in another screen, narrowed to the
 * same window the number was counted over. A plain link, not the router: the
 * admin pages are a static export, so the destination is a whole page either
 * way. The destination does not print the number itself yet; that arrives with
 * the first-page total on the orders call.
 */
export function DrillLink({ href, children }: { href: string; children: ReactNode }) {
  return (
    <a href={href} className={styles.drill}>
      {children}
    </a>
  );
}
