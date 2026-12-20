'use client';

import { useEffect, useId, useRef, type ReactNode } from 'react';
import { useFocusReturn } from '@/components/ui/use-focus-return';
import styles from './board.module.css';

/**
 * The board's dialog shell: a scrim, a panel that takes focus, Escape and the
 * scrim to close. Confirmations use the shared ConfirmSheet instead, which
 * already owns the danger contract for a removal.
 */
export function Sheet({
  open,
  title,
  onClose,
  children,
}: {
  open: boolean;
  title: string;
  onClose: () => void;
  children: ReactNode;
}) {
  const panelRef = useRef<HTMLDivElement>(null);
  const titleId = useId();
  // Before the focus effect below: the opener is read first, so closing the
  // sheet puts the keyboard user back on the control that opened it.
  useFocusReturn(open);
  useEffect(() => {
    if (!open) return;
    panelRef.current?.focus();
    const onKey = (event: KeyboardEvent) => {
      if (event.key === 'Escape') onClose();
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [open, onClose]);
  if (!open) return null;
  return (
    <div className={styles.sheetRoot}>
      {/* pointer-only scrim: Escape is the keyboard route, since this panel carries no close control */}
      {/* unslop-anything-ignore clickable-div */}
      <div className={styles.sheetScrim} onClick={onClose} aria-hidden="true" />
      <div ref={panelRef} tabIndex={-1} className={styles.sheetPanel} role="dialog" aria-modal="true" aria-labelledby={titleId}>
        <h2 className={styles.sheetTitle} id={titleId}>
          {title}
        </h2>
        {children}
      </div>
    </div>
  );
}
