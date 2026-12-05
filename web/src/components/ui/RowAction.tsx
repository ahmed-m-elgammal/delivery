'use client';

// A row action that stays quiet until it is used: editing keeps the button
// weight, turning something off and deleting read as plain text, and the
// destructive ones ask first through the shared sheet. Which ones ask, and
// which one is loudest, comes from lib/row-actions so it is tested once.
import { useState } from 'react';
import { isIrreversible, needsConfirm, type RowActionKind } from '@/lib/row-actions';
import { ConfirmSheet } from './ConfirmSheet';
import styles from './ui.module.css';

export function RowAction({
  kind,
  label,
  disabled = false,
  busy = false,
  confirm,
  onAct,
}: {
  kind: RowActionKind;
  label: string;
  disabled?: boolean;
  busy?: boolean;
  /** The words for the confirmation; required for an action that asks. */
  confirm?: { title: string; body: string; confirmLabel: string; cancelLabel: string };
  onAct: () => void;
}) {
  const [asking, setAsking] = useState(false);
  const asks = needsConfirm(kind) && confirm !== undefined;
  const className = isIrreversible(kind)
    ? `${styles.rowAction} ${styles.rowActionDanger}`
    : styles.rowAction;

  return (
    <>
      <button
        type="button"
        className={className}
        disabled={disabled || busy}
        onClick={() => (asks ? setAsking(true) : onAct())}
      >
        {label}
      </button>
      {asks ? (
        <ConfirmSheet
          open={asking}
          title={confirm.title}
          body={confirm.body}
          confirmLabel={confirm.confirmLabel}
          cancelLabel={confirm.cancelLabel}
          busy={busy}
          onCancel={() => setAsking(false)}
          onConfirm={() => {
            setAsking(false);
            onAct();
          }}
        />
      ) : null}
    </>
  );
}
