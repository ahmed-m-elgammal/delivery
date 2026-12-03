'use client';

import styles from './ui.module.css';

interface ToggleProps {
  checked: boolean;
  label: string;
  hint?: string;
  onChange: () => void;
  disabled?: boolean;
}

export function Toggle({ checked, label, hint, onChange, disabled = false }: ToggleProps) {
  return (
    <button
      type="button"
      role="switch"
      aria-checked={checked}
      aria-label={hint ? `${label}. ${hint}` : label}
      title={hint}
      className={styles.toggle}
      onClick={onChange}
      disabled={disabled}
    >
      <span className={`${styles.toggleTrack} ${checked ? styles.toggleTrackOn : ''}`}>
        <span className={styles.toggleKnob} />
      </span>
      <span>{label}</span>
    </button>
  );
}
