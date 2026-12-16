'use client';

// A side sheet for a form or a set of fields that would otherwise open inline
// and push the list it belongs to down the page. Escape, the scrim and the
// close button all leave it; focus goes back to whatever opened it.
import { useEffect, useId, useRef, type ReactNode } from 'react';
import { useI18n } from '@/i18n';
import { IconClose } from './icons';
import { pinPage, type ScrollLock } from './scroll-lock';
import layout from './layout.module.css';

export function Sheet({
  title,
  description,
  onClose,
  footer,
  children,
}: {
  title: string;
  description?: string;
  onClose: () => void;
  /** The commit row, pinned under the fields. */
  footer?: ReactNode;
  children: ReactNode;
}) {
  const { t } = useI18n();
  const titleId = useId();
  const panelRef = useRef<HTMLDivElement>(null);
  const closeRef = useRef<HTMLButtonElement>(null);
  const openerRef = useRef<HTMLElement | null>(null);

  useEffect(() => {
    openerRef.current = document.activeElement as HTMLElement | null;
    closeRef.current?.focus();
    const lock: ScrollLock = pinPage(window, document);
    const onKey = (event: KeyboardEvent) => {
      if (event.key === 'Escape') onClose();
    };
    window.addEventListener('keydown', onKey);
    return () => {
      window.removeEventListener('keydown', onKey);
      lock.release(false);
      openerRef.current?.focus();
    };
  }, [onClose]);

  return (
    <>
      <button
        type="button"
        className={layout.drawerScrim}
        aria-label={t('common.close')}
        onClick={onClose}
      />
      <div
        className={layout.drawerPanel}
        role="dialog"
        aria-modal="true"
        aria-labelledby={titleId}
        ref={panelRef}
      >
        <div className={layout.drawerHead}>
          <div className={layout.drawerTitleWrap}>
            <h2 className={layout.drawerTitle} id={titleId}>
              {title}
            </h2>
            {description ? <p className={layout.drawerDescription}>{description}</p> : null}
          </div>
          <button
            type="button"
            ref={closeRef}
            className={layout.drawerClose}
            aria-label={t('common.close')}
            onClick={onClose}
          >
            <IconClose size="sm" />
          </button>
        </div>
        <div className={layout.drawerBody}>{children}</div>
        {footer ? <div className={layout.drawerFoot}>{footer}</div> : null}
      </div>
    </>
  );
}
