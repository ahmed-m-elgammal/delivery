'use client';

// The numbers that matter, at the top of a screen: one row of tiles that all
// read the same way, so the eye can compare them instead of decoding each one.
import type { ReactNode } from 'react';
import layout from './layout.module.css';

export function StatRow({
  children,
  columns,
}: {
  children: ReactNode;
  /** How many tiles share a row on a wide screen. Omitted, the row fits as
   *  many as the width allows; set it so a row of four or six never leaves a
   *  hole at the end of the last line. */
  columns?: 2 | 3 | 4;
}) {
  const className = columns
    ? `${layout.stats} ${columns === 2 ? layout.statsTwo : columns === 3 ? layout.statsThree : layout.statsFour}`
    : layout.stats;
  return <div className={className}>{children}</div>;
}

export function StatTile({
  label,
  value,
  unit,
  hint,
  foot,
  tone = 'default',
}: {
  label: string;
  /** Already formatted for the locale: the tile never builds a number itself. */
  value: ReactNode;
  /** What the figure is counted in, kept small beside it. */
  unit?: string;
  /** One line saying what the figure covers, in the reader's words. */
  hint?: ReactNode;
  /** A delta pill or a comparison, under the value. */
  foot?: ReactNode;
  /** `lead` is the figure the screen is about; `alert` is one that needs action. */
  tone?: 'default' | 'lead' | 'alert';
}) {
  const toneClass =
    tone === 'lead' ? layout.statLead : tone === 'alert' ? layout.statAlert : '';
  return (
    <div className={toneClass ? `${layout.stat} ${toneClass}` : layout.stat}>
      <span className={layout.statLabel}>{label}</span>
      <span className={layout.statValue}>
        {value}
        {unit ? <span className={layout.statUnit}>{unit}</span> : null}
      </span>
      {foot ? <span className={layout.statFoot}>{foot}</span> : null}
      {hint ? <span className={layout.statHint}>{hint}</span> : null}
    </div>
  );
}
