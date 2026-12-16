'use client';

// One signal with one line about it, and at most one action. It earns its
// place on a screen: it appears where something needs the reader, not as the
// opening paragraph of every page.
import type { ReactNode } from 'react';
import { IconAlert, IconCheck, IconInfo } from './icons';
import layout from './layout.module.css';

export type CalloutTone = 'info' | 'success' | 'warning' | 'danger';

const toneClass: Record<CalloutTone, string> = {
  info: layout.calloutInfo,
  success: layout.calloutSuccess,
  warning: layout.calloutWarning,
  danger: layout.calloutDanger,
};

const toneIcon: Record<CalloutTone, ReactNode> = {
  info: <IconInfo size="sm" />,
  success: <IconCheck size="sm" />,
  warning: <IconAlert size="sm" />,
  danger: <IconAlert size="sm" />,
};

export function Callout({
  tone = 'info',
  title,
  children,
  action,
}: {
  tone?: CalloutTone;
  /** A few words naming the state, when the sentence alone would bury it. */
  title?: string;
  children: ReactNode;
  action?: ReactNode;
}) {
  return (
    <div className={`${layout.callout} ${toneClass[tone]}`} role="status">
      <span className={layout.calloutIcon}>{toneIcon[tone]}</span>
      <span className={layout.calloutText}>
        {title ? <span className={layout.calloutTitle}>{title} </span> : null}
        {children}
      </span>
      {action ? <span className={layout.calloutAction}>{action}</span> : null}
    </div>
  );
}
