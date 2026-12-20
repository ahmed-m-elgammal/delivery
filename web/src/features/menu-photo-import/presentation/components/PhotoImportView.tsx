'use client';

import { useEffect, useRef, useState } from 'react';
import Link from 'next/link';
import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { Pill } from '@/components/ui/Pill';
import { formatPlural } from '@/lib/format';
import { useI18n } from '@/i18n';
import type { PhotoImportState } from '../usePhotoImport';
import { ReviewRowItem } from './ReviewRowItem';
import styles from './photo.module.css';

export function PhotoImportView({ state }: { state: PhotoImportState }) {
  const { t, locale } = useI18n();
  const [photoOpen, setPhotoOpen] = useState(false);
  // One page is uploaded per review today. Multi-page review must map each row to its source page.
  const [photoZoomed, setPhotoZoomed] = useState(true);
  const photoTrigger = useRef<HTMLButtonElement>(null);
  const photoClose = useRef<HTMLButtonElement>(null);
  const photoScroll = useRef<HTMLDivElement>(null);
  useEffect(() => {
    if (!photoOpen) return;
    photoClose.current?.focus();
    requestAnimationFrame(() => {
      if (photoScroll.current) photoScroll.current.scrollLeft = 0;
    });
    const closeOnEscape = (event: KeyboardEvent) => {
      if (event.key === 'Escape') {
        // same landing spot as the Close button: the control that opened the
        // photo, not the body of the page behind it
        setPhotoOpen(false);
        photoTrigger.current?.focus();
        return;
      }
      if (event.key !== 'Tab') return;
      const buttons = Array.from(document.querySelectorAll<HTMLElement>('[data-photo-dialog] button'));
      const first = buttons[0];
      const last = buttons[buttons.length - 1];
      if (event.shiftKey && document.activeElement === first) {
        event.preventDefault();
        last?.focus();
      } else if (!event.shiftKey && document.activeElement === last) {
        event.preventDefault();
        first?.focus();
      }
    };
    window.addEventListener('keydown', closeOnEscape);
    return () => window.removeEventListener('keydown', closeOnEscape);
  }, [photoOpen, photoZoomed]);
  const plural = (base: string, value: number) =>
    formatPlural(value, locale, t, { one: `${base}.one`, two: `${base}.two`, few: `${base}.few`, many: `${base}.many` });

  if (state.step === 'working') {
    return (
      <div className={styles.page}>
        <EmptyState title={t('photo.workingTitle')} hint={t('photo.workingHint')} />
      </div>
    );
  }

  if (state.step === 'done') {
    return (
      <div className={styles.page}>
        <EmptyState title={plural('photo.sentTitle', state.sentCount)} hint={t('photo.sentHint')} />
        {state.alreadyThereCount > 0 ? <p className={styles.hint}>{plural('photo.alreadyThere', state.alreadyThereCount)}</p> : null}
        <div className={styles.actions}>
          <Button variant="secondary" onClick={state.startOver}>
            {t('photo.another')}
          </Button>
          <Link href="/menu/" className={styles.link}>
            {t('photo.backToMenu')}
          </Link>
        </div>
      </div>
    );
  }

  if (state.step === 'review') {
    const ready = state.rows.length - state.blockedCount;
    return (
      <div className={styles.page}>
        <p className={styles.hint}>{t('photo.reviewHint')}</p>
        <button ref={photoTrigger} type="button" className={styles.photoPreview} onClick={() => { setPhotoZoomed(true); setPhotoOpen(true); }} aria-label={t('photo.openSource')}>
          <img src={state.previewUrl} alt="" />
          <span>{t('photo.openSource')}</span>
        </button>
        <div className={styles.summary}>
          <Pill tone="success">{plural('photo.ready', ready)}</Pill>
          {state.checkCount > 0 ? <Pill tone="warning">{plural('photo.toCheck', state.checkCount)}</Pill> : null}
          {state.blockedCount > 0 ? <Pill tone="error">{plural('photo.blocked', state.blockedCount)}</Pill> : null}
          {state.unreadable > 0 ? <Pill tone="warning">{plural('photo.unreadable', state.unreadable)}</Pill> : null}
        </div>
        {state.rows.length === 0 ? <EmptyState title={t('photo.emptyTitle')} hint={t('photo.emptyHint')} /> : null}
        {state.rows.map((row) => (
          <ReviewRowItem key={row.id} row={row} state={state} />
        ))}
        {photoOpen ? (
          // The dialog is its own backdrop, so the click that closes it is the
          // only handler on it; Escape, the Close button and the Tab loop below
          // are the keyboard route, and the trigger takes focus back on close.
          // unslop-anything-ignore clickable-div
          <div className={styles.photoModal} role="dialog" aria-modal="true" aria-label={t('photo.sourceTitle')} data-photo-dialog onClick={(event) => { if (event.target === event.currentTarget) { setPhotoOpen(false); photoTrigger.current?.focus(); } }}>
            <div className={styles.photoModalContent}>
              <div className={styles.photoModalHead}>
                <strong>{t('photo.sourceTitle')}</strong>
                <div className={styles.photoModalActions}>
                  <Button variant="secondary" onClick={() => setPhotoZoomed((current) => !current)}>{t(photoZoomed ? 'photo.showWhole' : 'photo.showDetail')}</Button>
                  <Button ref={photoClose} variant="secondary" onClick={() => { setPhotoOpen(false); photoTrigger.current?.focus(); }}>{t('photo.closeSource')}</Button>
                </div>
              </div>
              <div ref={photoScroll} className={styles.photoModalScroll}><img className={photoZoomed ? styles.photoZoomed : undefined} src={state.previewUrl} alt={t('photo.sourceTitle')} /></div>
            </div>
          </div>
        ) : null}
        {state.error ? (
          <p className={styles.errorText} role="alert">
            {t(`photo.error.${state.error}`)}
          </p>
        ) : null}
        <div className={styles.actions}>
          <Button variant="secondary" onClick={state.startOver} disabled={state.submitting}>
            {t('photo.otherPhoto')}
          </Button>
          <Button onClick={() => void state.confirm()} disabled={ready === 0 || state.blockedCount > 0 || state.submitting}>
            {state.submitting ? t('photo.sending') : plural('photo.import', ready)}
          </Button>
        </div>
      </div>
    );
  }

  return (
    <div className={styles.page}>
      <p className={styles.hint}>{t('photo.intro')}</p>
      <ol className={styles.steps}>
        <li>{t('photo.step1')}</li>
        <li>{t('photo.step2')}</li>
        <li>{t('photo.step3')}</li>
      </ol>
      {state.connected ? null : <p className={styles.errorText}>{t('photo.error.notConnected')}</p>}
      {state.error && state.error !== 'notConnected' ? (
        <p className={styles.errorText} role="alert">
          {t(`photo.error.${state.error}`)}
        </p>
      ) : null}
      <label className={styles.fileButton}>
        {t('photo.choose')}
        <input
          type="file"
          accept="image/jpeg,image/png,image/webp"
          className={styles.fileInput}
          onChange={(event) => {
            const file = event.target.files?.[0];
            if (file) void state.choosePhoto(file);
          }}
        />
      </label>
    </div>
  );
}
