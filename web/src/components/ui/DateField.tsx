'use client';

import { useEffect, useId, useState } from 'react';
import { useI18n } from '@/i18n';
import { dayToField, fieldToDay, isDayInputComplete, maskDayInput } from '@/lib/date-field';
import styles from './ui.module.css';

interface DateFieldProps {
  label: string;
  /** A stored ISO day (2026-12-05), or '' for no day. */
  value: string;
  onChange: (isoDay: string) => void;
}

/**
 * One day, typed and shown day first in both languages (31-12-2026), so an
 * Arabic screen can never read a day as a month. A half-typed day is not an
 * error; a full one that is not a real date says so and is not sent.
 */
export function DateField({ label, value, onChange }: DateFieldProps) {
  const { t } = useI18n();
  const id = useId();
  const errorId = `${id}-error`;
  const [text, setText] = useState(() => dayToField(value));
  const [wrong, setWrong] = useState(false);

  // The day can be cleared from outside the field, so the field follows the value.
  useEffect(() => {
    setText(dayToField(value));
    setWrong(false);
  }, [value]);

  const typed = (raw: string) => {
    const masked = maskDayInput(raw);
    setText(masked);
    if (masked === '') {
      setWrong(false);
      onChange('');
      return;
    }
    if (!isDayInputComplete(masked)) {
      setWrong(false);
      return;
    }
    const day = fieldToDay(masked);
    setWrong(day === null);
    if (day !== null) onChange(day);
  };

  return (
    <div className={styles.field}>
      <label className={styles.fieldLabel} htmlFor={id}>
        {label}
      </label>
      <div className={styles.fieldControl}>
        <input
          id={id}
          className={styles.input}
          type="text"
          inputMode="numeric"
          autoComplete="off"
          dir="ltr"
          placeholder={t('dateField.order')}
          value={text}
          aria-invalid={wrong ? true : undefined}
          aria-describedby={wrong ? errorId : undefined}
          onChange={(event) => typed(event.target.value)}
        />
      </div>
      {wrong ? (
        <span className={styles.fieldError} id={errorId} role="alert">
          {t('dateField.invalid')}
        </span>
      ) : null}
    </div>
  );
}
