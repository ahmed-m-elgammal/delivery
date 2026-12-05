'use client';

import styles from './ui.module.css';

interface ToggleProps {
  checked: boolean;
  label: string;
  hint?: string;
  /** Full accessible name when the visible label is only a state word such as On. */
  ariaLabel?: string;
  /** Extra class on the label span, for screens that hide the word and keep the switch. */
  labelClassName?: string;
  onChange: () => void;
  disabled?: boolean;
}

export function Toggle({
  checked,
  label,
  hint,
  ariaLabel,
  labelClassName,
  onChange,
  disabled = false,
}: ToggleProps) {
  return (
    <button
      type="button"
      role="switch"
      aria-checked={checked}
      aria-label={ariaLabel ?? (hint ? `${label}. ${hint}` : label)}
      title={hint}
      className={styles.toggle}
      onClick={onChange}
      disabled={disabled}
    >
      <span className={`${styles.toggleTrack} ${checked ? styles.toggleTrackOn : ''}`}>
        <span className={styles.toggleKnob} />
      </span>
      <span className={labelClassName}>{label}</span>
    </button>
  );
}
