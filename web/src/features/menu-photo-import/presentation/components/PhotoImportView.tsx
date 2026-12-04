'use client';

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
        <div className={styles.summary}>
          <Pill tone="success">{plural('photo.ready', ready)}</Pill>
          {state.blockedCount > 0 ? <Pill tone="error">{plural('photo.blocked', state.blockedCount)}</Pill> : null}
          {state.unreadable > 0 ? <Pill tone="warning">{plural('photo.unreadable', state.unreadable)}</Pill> : null}
        </div>
        {state.rows.length === 0 ? <EmptyState title={t('photo.emptyTitle')} hint={t('photo.emptyHint')} /> : null}
        {state.rows.map((row) => (
          <ReviewRowItem key={row.id} row={row} state={state} />
        ))}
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
            {state.submitting ? t('photo.sending') : plural('photo.confirm', ready)}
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
