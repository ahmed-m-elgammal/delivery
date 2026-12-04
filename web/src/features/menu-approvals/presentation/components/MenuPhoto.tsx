'use client';

import { useEffect, useState } from 'react';
import { Button } from '@/components/ui/Button';
import { useI18n } from '@/i18n';
import { photoGateway } from '@/features/menu-photo-import/data';
import styles from './approvals.module.css';

type Phase = 'hidden' | 'loading' | 'shown' | 'failed';

/**
 * The menu photo an imported item was read from, so an admin approves against
 * the photo and not blind. Loaded only when asked: a queue of many items would
 * otherwise download every photo at once.
 */
export function MenuPhoto({ photoKey }: { photoKey: string }) {
  const { t } = useI18n();
  const [phase, setPhase] = useState<Phase>('hidden');
  const [url, setUrl] = useState<string | null>(null);

  useEffect(() => () => {
    if (url) URL.revokeObjectURL(url);
  }, [url]);

  const show = async () => {
    if (!photoGateway) {
      setPhase('failed');
      return;
    }
    setPhase('loading');
    try {
      setUrl(URL.createObjectURL(await photoGateway.download(photoKey)));
      setPhase('shown');
    } catch {
      setPhase('failed');
    }
  };

  if (phase === 'shown' && url) {
    return (
      <>
        {/* eslint-disable-next-line @next/next/no-img-element */}
        <img src={url} alt={t('approvals.photo.alt')} className={styles.photo} />
        <Button variant="ghost" onClick={() => setPhase('hidden')}>
          {t('approvals.photo.hide')}
        </Button>
      </>
    );
  }
  return (
    <>
      <Button variant="secondary" onClick={() => void show()} disabled={phase === 'loading'}>
        {phase === 'loading' ? t('approvals.photo.loading') : t('approvals.photo.show')}
      </Button>
      {phase === 'failed' ? <span className={styles.errorText} role="alert">{t('approvals.photo.failed')}</span> : null}
    </>
  );
}
