'use client';

import type { AnchorHTMLAttributes, ReactNode } from 'react';
import styles from './ui.module.css';

type Variant = 'primary' | 'secondary' | 'ghost';

interface LinkButtonProps extends AnchorHTMLAttributes<HTMLAnchorElement> {
  variant?: Variant;
  children: ReactNode;
}

const variantClass: Record<Variant, string> = {
  primary: styles.buttonPrimary,
  secondary: styles.buttonSecondary,
  ghost: styles.buttonGhost,
};

/** A link that looks and sizes like a Button: tel: and directions targets. */
export function LinkButton({ variant = 'secondary', children, className, ...rest }: LinkButtonProps) {
  const classes = [styles.button, variantClass[variant], styles.linkButton, className ?? '']
    .filter(Boolean)
    .join(' ');
  return (
    <a {...rest} className={classes}>
      {children}
    </a>
  );
}
