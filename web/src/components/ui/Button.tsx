'use client';

import type { ButtonHTMLAttributes, ReactNode } from 'react';
import styles from './ui.module.css';

/**
 * `tonal` means "this one is chosen": a soft brand surface with brand text, so
 * the filled crimson keeps one meaning on a screen, the primary action.
 */
type Variant = 'primary' | 'secondary' | 'ghost' | 'success' | 'tonal';

interface ButtonProps extends ButtonHTMLAttributes<HTMLButtonElement> {
  variant?: Variant;
  block?: boolean;
  children: ReactNode;
}

const variantClass: Record<Variant, string> = {
  primary: styles.buttonPrimary,
  secondary: styles.buttonSecondary,
  ghost: styles.buttonGhost,
  success: styles.buttonSuccess,
  tonal: styles.buttonTonal,
};

export function Button({ variant = 'primary', block = false, children, ...rest }: ButtonProps) {
  const className = [
    styles.button,
    variantClass[variant],
    block ? styles.buttonBlock : '',
    rest.className ?? '',
  ]
    .filter(Boolean)
    .join(' ');
  return (
    <button type="button" {...rest} className={className}>
      {children}
    </button>
  );
}
