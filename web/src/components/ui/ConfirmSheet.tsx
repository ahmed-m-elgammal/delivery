'use client';

// The one confirmation every destructive action uses. It says what will
// happen, offers a quiet way out, and puts the action itself in danger weight
// so it can only be reached on purpose. Phone: a bottom sheet. Wider: a card.
import { useEffect, useId, useRef } from 'react';
import { Button } from './Button';
import { useFocusReturn } from './use-focus-return';
import styles from './ui.module.css';

export function ConfirmSheet({
  open,
  title,
  body,
  confirmLabel,
  cancelLabel,
  confirmTone = 'danger',
  busy = false,
  confirmDisabled = false,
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
  /**
   * Holds the action while the sheet itself says why it cannot be taken - a
   * section removal on a section that still holds items. Cancel stays live.
   */
  confirmDisabled?: boolean;
  onConfirm: () => void;
  onCancel: () => void;
}) {
  const panelRef = useRef<HTMLDivElement>(null);
  const titleId = useId();
  // Declared before the focus effect below, so it reads the control that
  // opened the sheet and not the sheet itself.
  useFocusReturn(open);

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
      {/* A pointer-only way out, so it stays a div: a button here would add a
          control to the tab order that does nothing Cancel and Escape do not,
          and a screen reader would announce it. Escape and Cancel are the
          keyboard route. */}
      {/* unslop-anything-ignore clickable-div */}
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
          <Button variant={confirmTone} onClick={onConfirm} disabled={busy || confirmDisabled}>
            {confirmLabel}
          </Button>
        </div>
      </div>
    </div>
  );
}
