'use client';

import { BidiText } from '@/components/ui/BidiText';
import { EmptyState } from '@/components/ui/EmptyState';
import { Pill } from '@/components/ui/Pill';
import { IconBell } from '@/components/ui/icons';
import { useI18n } from '@/i18n';
import { formatClock, formatItemsLabel } from '@/lib/format';
import { noticeState, noticeStateKey, type VendorNotification } from '../../domain/notification';
import styles from './notifications.module.css';

/**
 * What came in, newest first, with the step each order is on now. An order the
 * shop never saw is still drawn as waiting for it; one it took says so; one that
 * is gone reads as finished. That is what keeps the list from claiming work that
 * no longer exists.
 */
export function NotificationList({ items }: { items: VendorNotification[] }) {
  const { t, locale } = useI18n();

  if (items.length === 0) {
    return (
      <EmptyState
        title={t('notif.emptyTitle')}
        hint={t('notif.emptyHint')}
        icon={<IconBell />}
      />
    );
  }

  return (
    <ul className={styles.list}>
      {items.map((item) => {
        const waiting = noticeState(item) === 'waiting';
        return (
          <li
            key={item.id}
            className={[styles.row, item.readAt === null ? styles.rowUnread : ''].filter(Boolean).join(' ')}
          >
            <div>
              <span className={styles.head}>
                <BidiText className={styles.code}>{item.orderCode}</BidiText>
                <span className={styles.time}>{formatClock(item.createdAt, locale)}</span>
              </span>
              <div className={styles.detail}>{formatItemsLabel(item.itemCount, locale, t)}</div>
            </div>
            <Pill tone={waiting ? 'error' : 'neutral'}>{t(noticeStateKey(item))}</Pill>
          </li>
        );
      })}
    </ul>
  );
}
