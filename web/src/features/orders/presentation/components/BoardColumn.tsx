'use client';

import { EmptyState } from '@/components/ui/EmptyState';
import { IconReceipt } from '@/components/ui/icons';
import { useI18n } from '@/i18n';
import { formatCount } from '@/lib/format';
import type { VendorOrder, VendorStep } from '../../domain/types';
import { OrderCard } from './OrderCard';
import styles from './orders.module.css';

interface BoardColumnProps {
  titleKey: string;
  emptyKey: string;
  /** One plain line saying what to do with this column. */
  plainKey: string;
  orders: VendorOrder[];
  pending: string[];
  prepDefaultMinutes: number;
  urgentSeconds: number;
  readyColumn?: boolean;
  onAccept: (partId: string) => void;
  onReject: (partId: string) => void;
  onMarkReady: (partId: string) => void;
  onAdvance: (partId: string, step: VendorStep) => void;
  onCallRider: (partId: string) => void;
}

export function BoardColumn({
  titleKey,
  emptyKey,
  plainKey,
  orders,
  pending,
  prepDefaultMinutes,
  urgentSeconds,
  readyColumn = false,
  onAccept,
  onReject,
  onMarkReady,
  onAdvance,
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

      <p className={styles.columnPlain}>{t(plainKey)}</p>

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
              key={order.partId}
              order={order}
              pending={pending.includes(order.partId)}
              prepDefaultMinutes={prepDefaultMinutes}
              urgentSeconds={urgentSeconds}
              onAccept={onAccept}
              onReject={onReject}
              onMarkReady={onMarkReady}
              onAdvance={onAdvance}
              onCallRider={onCallRider}
            />
          ))
        )}
      </div>
    </section>
  );
}
