'use client';

import type { ButtonHTMLAttributes, ReactNode } from 'react';
import styles from './ui.module.css';

type Variant = 'primary' | 'secondary' | 'ghost' | 'success';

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
