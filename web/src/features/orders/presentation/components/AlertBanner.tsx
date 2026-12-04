'use client';

import { Button } from '@/components/ui/Button';
import { IconAlert } from '@/components/ui/icons';
import { useI18n } from '@/i18n';
import { formatCountdown } from '@/lib/format';
import { useNow } from '../useNow';
import type { VendorOrder } from '../../domain/types';
import styles from './orders.module.css';

interface AlertBannerProps {
  order: VendorOrder | null;
  onOpenOrder: (partId: string) => void;
}

/** The 2 minute backstop made visible: one line naming the order and the clock. */
export function AlertBanner({ order, onOpenOrder }: AlertBannerProps) {
  const { t, locale } = useI18n();
  // The banner's own second hand, so the board above it never re-renders.
  const now = useNow(1000);
  if (!order || !order.acceptDeadlineAt) return null;

  const secondsLeft = Math.max(0, Math.round((Date.parse(order.acceptDeadlineAt) - now) / 1000));
  const waiting = t('alert.waiting', { order: order.number });
  const callsIn = t('alert.callsIn', {
    countdown: formatCountdown(secondsLeft, locale),
  });

  return (
    <div className={styles.alert}>
      <span className={styles.alertIcon} aria-hidden="true">
        <IconAlert />
      </span>
      <div className={styles.alertBody}>
        <span className={styles.alertTitle}>
          <span aria-live="polite">
            {secondsLeft > 0 ? waiting : t('alert.overdue', { order: order.number })}
          </span>
          {secondsLeft > 0 ? (
            <>
              {' '}
              <span aria-hidden="true">{callsIn}</span>
            </>
          ) : null}
        </span>
        <span className={styles.alertSubtitle}>{t('alert.subtitle')}</span>
      </div>
      <Button variant="secondary" onClick={() => onOpenOrder(order.partId)}>
        {t('alert.open')}
      </Button>
    </div>
  );
}
