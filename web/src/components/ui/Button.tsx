'use client';

import type { ButtonHTMLAttributes, ReactNode, Ref } from 'react';
import styles from './ui.module.css';

type Variant = 'primary' | 'secondary' | 'ghost' | 'success';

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
