'use client';

import { Button } from '@/components/ui/Button';
import { Pill } from '@/components/ui/Pill';
import { PriceLabel } from '@/components/ui/PriceLabel';
import { IconClock, IconPhone } from '@/components/ui/icons';
import { useI18n } from '@/i18n';
import { formatClock, formatCount, formatCountdown, formatItemsLabel } from '@/lib/format';
import { useNow } from '../useNow';
import type { VendorOrder } from '../../domain/types';
import styles from './orders.module.css';

interface OrderCardProps {
  order: VendorOrder;
  pending: boolean;
  /** Settings default used when the branch has no preparation time. */
  prepDefaultMinutes: number;
  /** Seconds left at which the countdown turns critical (half the alert window). */
  urgentSeconds: number;
  onAccept: (partId: string) => void;
  onReject: (partId: string) => void;
  onMarkReady: (partId: string) => void;
  onCallRider: (partId: string) => void;
}

export function OrderCard({
  order,
  pending,
  prepDefaultMinutes,
  urgentSeconds,
  onAccept,
  onReject,
  onMarkReady,
  onCallRider,
}: OrderCardProps) {
  const { t, locale } = useI18n();
  // The ticker lives in the card, not on the page: a card with a countdown
  // ticks every second, a card without one only every minute (the "assigned N
  // min ago" line), and the board and its columns never re-render on a timer.
  const now = useNow(order.acceptDeadlineAt ? 1000 : 60_000);
  const lines = order.lines.map((line) => ({
    key: `${line.nameEn}-${line.quantity}`,
    text: `${formatCount(line.quantity, locale)}× ${locale === 'ar' ? line.nameAr : line.nameEn}`,
  }));

  const secondsLeft =
    order.acceptDeadlineAt !== null
      ? Math.max(0, Math.round((Date.parse(order.acceptDeadlineAt) - now) / 1000))
      : null;
  const urgent = secondsLeft !== null && secondsLeft <= urgentSeconds;

  return (
    <article
      id={`order-${order.partId}`}
      className={`${styles.card} ${urgent ? styles.cardAlert : ''}`}
      aria-label={t('order.number', { order: order.number })}
      tabIndex={-1}
    >
      <div className={styles.cardHeader}>
        <span>
          #{order.number} · {formatItemsLabel(order.itemCount, locale, t)} ·{' '}
          <PriceLabel piasters={order.totalPiasters} />
        </span>
        {order.status === 'ready' ? <Pill tone="success">{t('order.readyChip')}</Pill> : null}
      </div>

      <div className={styles.cardLines}>
        {lines.map((line) => (
          <span key={line.key}>{line.text}</span>
        ))}
      </div>

      <span className={styles.cardMeta}>
        {t('order.cashOnDelivery')} · {locale === 'ar' ? order.areaAr : order.areaEn}
      </span>

      {order.customer && (order.customer.name || order.customer.phone) ? (
        <span className={styles.customerLine}>
          {order.customer.name}
          {order.customer.name && order.customer.phone ? ' · ' : ''}
          {order.customer.phone ? (
            <a
              className={styles.customerPhone}
              href={`tel:${order.customer.phone}`}
              aria-label={t('order.callCustomer', { phone: order.customer.phone })}
              dir="ltr"
            >
              {order.customer.phone}
            </a>
          ) : null}
        </span>
      ) : null}

      {secondsLeft !== null ? (
        <div className={styles.countdownBlock}>
          <span
            className={`${styles.countdown} ${urgent ? styles.countdownCritical : ''}`}
          >
            {formatCountdown(secondsLeft, locale)}
          </span>
          <span className={styles.countdownCaption}>{t('order.leftToAccept')}</span>
        </div>
      ) : null}

      {order.status === 'new' ? (
        <div className={styles.actions}>
          <Button variant="primary" disabled={pending} onClick={() => onAccept(order.partId)}>
            {t('order.accept')}
          </Button>
          <Button variant="secondary" disabled={pending} onClick={() => onReject(order.partId)}>
            {t('order.reject')}
          </Button>
        </div>
      ) : null}

      {order.status === 'preparing' ? (
        <>
          {order.acceptedAt ? (
            <span className={styles.cardMeta}>
              {t('order.acceptedAt', {
                time: formatClock(order.acceptedAt, locale),
                minutes: formatCount(
                  order.prepMinutes ?? prepDefaultMinutes,
                  locale,
                ),
              })}
            </span>
          ) : null}
          <Button variant="primary" block disabled={pending} onClick={() => onMarkReady(order.partId)}>
            {t('order.markReady')}
          </Button>
        </>
      ) : null}

      {order.status === 'ready' ? (
        <>
          <span className={styles.riderLine}>
            <IconClock size="sm" />
            {order.rider
              ? `${t('order.rider', {
                  name: locale === 'ar' ? order.rider.nameAr : order.rider.nameEn,
                })} · ${t('order.riderAssigned', {
                  minutes: formatCount(
                    Math.max(0, Math.round((now - Date.parse(order.rider.assignedAt)) / 60000)),
                    locale,
                  ),
                })}`
              : t('order.riderUnassigned')}
          </span>
          <Button variant="secondary" block onClick={() => onCallRider(order.partId)}>
            <IconPhone size="sm" />
            {t('order.callRider')}
          </Button>
        </>
      ) : null}
    </article>
  );
}
