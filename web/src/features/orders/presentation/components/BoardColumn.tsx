'use client';

import { EmptyState } from '@/components/ui/EmptyState';
import { IconReceipt } from '@/components/ui/icons';
import { useI18n } from '@/i18n';
import { formatCount } from '@/lib/format';
import type { VendorOrder } from '../../domain/types';
import { OrderCard } from './OrderCard';
import styles from './orders.module.css';

interface BoardColumnProps {
  titleKey: string;
  emptyKey: string;
  orders: VendorOrder[];
  now: number;
  pending: string[];
  readyColumn?: boolean;
  onAccept: (orderNumber: string) => void;
  onReject: (orderNumber: string) => void;
  onMarkReady: (orderNumber: string) => void;
  onCallRider: (orderNumber: string) => void;
}

export function BoardColumn({
  titleKey,
  emptyKey,
  orders,
  now,
  pending,
  readyColumn = false,
  onAccept,
  onReject,
  onMarkReady,
  onCallRider,
}: BoardColumnProps) {
  const { t, locale } = useI18n();

  return (
    <section className={`${styles.column} ${readyColumn ? styles.columnReady : ''}`}>
      <header className={styles.columnHeader}>
        <span>{t(titleKey)}</span>
        <span aria-hidden="true">·</span>
        <span className={styles.columnCount}>{formatCount(orders.length, locale)}</span>
      </header>

      <div className={styles.cards}>
        {orders.length === 0 ? (
          <EmptyState
            title={t(emptyKey)}
            hint={t('board.emptyHint')}
            icon={<IconReceipt size="sm" />}
          />
        ) : (
          orders.map((order) => (
            <OrderCard
              key={order.number}
              order={order}
              now={now}
              pending={pending.includes(order.number)}
              onAccept={onAccept}
              onReject={onReject}
              onMarkReady={onMarkReady}
              onCallRider={onCallRider}
            />
          ))
        )}
      </div>
    </section>
  );
}
