'use client';

import { useId, type InputHTMLAttributes, type ReactNode } from 'react';
import styles from './ui.module.css';

interface TextFieldProps extends Omit<InputHTMLAttributes<HTMLInputElement>, 'id'> {
  label: string;
  error?: string | null;
  trailing?: ReactNode;
  /** Keeps the label for screen readers when the screen already shows the name next to the field. */
  hideLabel?: boolean;
}

export function TextField({ label, error, trailing, hideLabel = false, ...rest }: TextFieldProps) {
  const id = useId();
  const errorId = `${id}-error`;
  return (
    <div className={styles.field}>
      <label className={hideLabel ? 'visually-hidden' : styles.fieldLabel} htmlFor={id}>
        {label}
      </label>
      <div className={styles.fieldControl}>
        <input
          id={id}
          className={`${styles.input} ${trailing ? styles.inputWithTrailing : ''}`}
          aria-invalid={error ? true : undefined}
          aria-describedby={error ? errorId : undefined}
          {...rest}
        />
        {trailing ? <span className={styles.fieldTrailing}>{trailing}</span> : null}
      </div>
      {error ? (
        <span className={styles.fieldError} id={errorId} role="alert">
          {error}
        </span>
      ) : null}
    </div>
  );
}
