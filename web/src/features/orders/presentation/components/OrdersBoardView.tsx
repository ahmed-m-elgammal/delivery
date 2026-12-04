'use client';

import { useState } from 'react';
import { Button } from '@/components/ui/Button';
import { IconAlert, IconRefresh } from '@/components/ui/icons';
import { useI18n } from '@/i18n';
import type { OrderStatus } from '../../domain/types';
import { AlertBanner } from './AlertBanner';
import { BoardColumn } from './BoardColumn';
import { StatTiles } from './StatTiles';
import type { OrdersBoardState } from '../useOrdersBoard';
import styles from './orders.module.css';

const COLUMNS: Array<{ status: OrderStatus; titleKey: string; emptyKey: string }> = [
  { status: 'new', titleKey: 'board.columnNew', emptyKey: 'board.emptyNew' },
  { status: 'preparing', titleKey: 'board.columnPreparing', emptyKey: 'board.emptyPreparing' },
  { status: 'ready', titleKey: 'board.columnReady', emptyKey: 'board.emptyReady' },
];

export function OrdersBoardView({ state, now }: { state: OrdersBoardState; now: number }) {
  const { t } = useI18n();
  const [notice, setNotice] = useState<string | null>(null);
  const { board, byStatus, unaccepted, pending } = state;

  const oldestUnaccepted = [...unaccepted].sort(
    (a, b) => Date.parse(a.placedAt) - Date.parse(b.placedAt),
  )[0];

  const openOrder = (orderNumber: string) => {
    const element = document.getElementById(`order-${orderNumber}`);
    element?.scrollIntoView({ behavior: 'smooth', block: 'center' });
    element?.focus({ preventScroll: true });
  };

  const callRider = (orderNumber: string) => {
    const phone = board?.orders.find((order) => order.number === orderNumber)?.rider?.phone;
    if (phone) {
      setNotice(null);
      window.location.href = `tel:${phone}`;
    } else {
      setNotice(t('order.riderNoPhone'));
    }
  };

  if (!board) {
    return (
      <div className={styles.page}>
        <p className={styles.subtitle}>{t('common.loading')}</p>
      </div>
    );
  }

  return (
    <div className={styles.page}>
      <p className={styles.subtitle}>{t('board.subtitle')}</p>

      <StatTiles
        counts={{
          new: byStatus.new.length,
          preparing: byStatus.preparing.length,
          ready: byStatus.ready.length,
        }}
        todaySalesPiasters={board.todaySalesPiasters}
      />

      <AlertBanner order={oldestUnaccepted ?? null} now={now} onOpenOrder={openOrder} />

      {state.error ? (
        <div className={styles.errorBar} role="alert">
          <IconAlert size="sm" />
          <span>{t('order.actionFailed')}</span>
          <Button variant="ghost" onClick={state.reload}>
            <IconRefresh size="sm" />
            {t('common.retry')}
          </Button>
        </div>
      ) : null}

      <div className={styles.board}>
        {COLUMNS.map((column) => (
          <BoardColumn
            key={column.status}
            titleKey={column.titleKey}
            emptyKey={column.emptyKey}
            orders={byStatus[column.status]}
            now={now}
            pending={pending}
            readyColumn={column.status === 'ready'}
            onAccept={state.accept}
            onReject={state.reject}
            onMarkReady={state.markReady}
            onCallRider={(orderNumber) => callRider(orderNumber)}
          />
        ))}
      </div>

      {notice ? (
        <p className={styles.cardMeta} role="status">
          {notice}
        </p>
      ) : null}

      <p className={styles.footerNote}>{t('footer.note')}</p>
    </div>
  );
}
