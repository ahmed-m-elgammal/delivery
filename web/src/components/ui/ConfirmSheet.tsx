'use client';

// The one confirmation every destructive action uses. It says what will
// happen, offers a quiet way out, and puts the action itself in danger weight
// so it can only be reached on purpose. Phone: a bottom sheet. Wider: a card.
import { useEffect, useId, useRef } from 'react';
import { Button } from './Button';
import styles from './ui.module.css';

export function ConfirmSheet({
  open,
  title,
  body,
  confirmLabel,
  cancelLabel,
  confirmTone = 'danger',
  busy = false,
  onConfirm,
  onCancel,
}: {
  open: boolean;
  title: string;
  body: string;
  confirmLabel: string;
  cancelLabel: string;
  /**
   * `danger` (the default) is the commit step of a destructive sheet and
   * nothing else. A step that only queues a change for approval - a section
   * move, a rename - passes `primary`, so red keeps its one meaning.
   */
  confirmTone?: 'danger' | 'primary';
  busy?: boolean;
  onConfirm: () => void;
  onCancel: () => void;
}) {
  const panelRef = useRef<HTMLDivElement>(null);
  const titleId = useId();

  useEffect(() => {
    if (!open) return;
    // focus lands on the sheet, not on the destructive button
    panelRef.current?.focus();
    const onKey = (event: KeyboardEvent) => {
      if (event.key === 'Escape') onCancel();
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [open, onCancel]);

  if (!open) return null;

  return (
    <div className={styles.sheetRoot}>
      <div className={styles.sheetScrim} onClick={onCancel} aria-hidden="true" />
      <div
        ref={panelRef}
        tabIndex={-1}
        className={styles.sheetPanel}
        role="dialog"
        aria-modal="true"
        aria-labelledby={titleId}
      >
        <h2 className={styles.sheetTitle} id={titleId}>
          {title}
        </h2>
        <p className={styles.sheetBody}>{body}</p>
        <div className={styles.sheetActions}>
          <Button variant="secondary" onClick={onCancel} disabled={busy}>
            {cancelLabel}
          </Button>
          <Button variant={confirmTone} onClick={onConfirm} disabled={busy}>
            {confirmLabel}
          </Button>
        </div>
      </div>
    </div>
  );
}
