'use client';

import type { ButtonHTMLAttributes, ReactNode, Ref } from 'react';
import styles from './ui.module.css';

/**
 * `tonal` means "this one is chosen": a soft brand surface with brand text, so
 * the filled crimson keeps one meaning on a screen, the primary action.
 * `danger` is the commit step of a destructive sheet, and nothing else.
 */
type Variant = 'primary' | 'secondary' | 'ghost' | 'success' | 'tonal' | 'danger';

interface ButtonProps extends ButtonHTMLAttributes<HTMLButtonElement> {
  variant?: Variant;
  block?: boolean;
  children: ReactNode;
  /** Handed to the button itself, so a screen can put focus back on it. */
  ref?: Ref<HTMLButtonElement>;
}

const variantClass: Record<Variant, string> = {
  primary: styles.buttonPrimary,
  secondary: styles.buttonSecondary,
  ghost: styles.buttonGhost,
  success: styles.buttonSuccess,
  tonal: styles.buttonTonal,
  danger: styles.buttonDanger,
};

export function Button({ variant = 'primary', block = false, children, ref, ...rest }: ButtonProps) {
  const className = [
    styles.button,
    variantClass[variant],
    block ? styles.buttonBlock : '',
    rest.className ?? '',
  ]
    .filter(Boolean)
    .join(' ');
  return (
    <button type="button" {...rest} ref={ref} className={className}>
      {children}
    </button>
  );
}
