'use client';

import { useState } from 'react';
import { InsightCard, InsightLead } from '@/components/insight/Insight';
import { Button } from '@/components/ui/Button';
import { IconAlert, IconRefresh } from '@/components/ui/icons';
import { useI18n } from '@/i18n';
import { formatCount } from '@/lib/format';
import type { OrderStatus } from '../../domain/types';
import { AlertBanner } from './AlertBanner';
import { BoardColumn } from './BoardColumn';
import { StatTiles } from './StatTiles';
import { vendorBoardLead } from '../plain-vendor-board';
import type { OrdersBoardState } from '../useOrdersBoard';
import styles from './orders.module.css';

const COLUMNS: Array<{ status: OrderStatus; titleKey: string; emptyKey: string; plainKey: string }> = [
  { status: 'new', titleKey: 'board.columnNew', emptyKey: 'board.emptyNew', plainKey: 'vendor.plain.board.column.new' },
  {
    status: 'preparing',
    titleKey: 'board.columnPreparing',
    emptyKey: 'board.emptyPreparing',
    plainKey: 'vendor.plain.board.column.preparing',
  },
  {
    status: 'ready',
    titleKey: 'board.columnReady',
    emptyKey: 'board.emptyReady',
    plainKey: 'vendor.plain.board.column.ready',
  },
  // only a vendor that delivers with its own riders ever fills this one, so it
  // appears when the first part goes out and leaves when the last one lands
  { status: 'out', titleKey: 'board.columnOut', emptyKey: 'board.emptyOut', plainKey: 'vendor.plain.board.column.out' },
];

interface OrdersBoardViewProps {
  state: OrdersBoardState;
  /** Settings the cards read: the alert window's urgent point and the prep default. */
  urgentSeconds: number;
  prepDefaultMinutes: number;
}

export function OrdersBoardView({ state, urgentSeconds, prepDefaultMinutes }: OrdersBoardViewProps) {
  const { t, locale } = useI18n();
  const [notice, setNotice] = useState<string | null>(null);
  const { board, byStatus, unaccepted, pending } = state;

  const showOut = byStatus.out.length > 0;
  const columns = showOut ? COLUMNS : COLUMNS.filter((column) => column.status !== 'out');
  const oldestUnaccepted = [...unaccepted].sort(
    (a, b) => Date.parse(a.placedAt) - Date.parse(b.placedAt),
  )[0];

  const openOrder = (partId: string) => {
    const element = document.getElementById(`order-${partId}`);
    element?.scrollIntoView({ behavior: 'smooth', block: 'center' });
    element?.focus({ preventScroll: true });
  };

  const callRider = (partId: string) => {
    const phone = board?.orders.find((order) => order.partId === partId)?.rider?.phone;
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

      <InsightCard title={t('vendor.plain.board.summaryTitle')}>
        <InsightLead
          lead={t(
            vendorBoardLead(
              { toAccept: byStatus.new.length, preparing: byStatus.preparing.length, ready: byStatus.ready.length },
              { count: (value) => formatCount(value, locale) },
            ).key,
            vendorBoardLead(
              { toAccept: byStatus.new.length, preparing: byStatus.preparing.length, ready: byStatus.ready.length },
              { count: (value) => formatCount(value, locale) },
            ).vars,
          )}
          means={t('vendor.plain.board.means')}
        />
      </InsightCard>

      <StatTiles
        counts={{
          new: byStatus.new.length,
          preparing: byStatus.preparing.length,
          ready: byStatus.ready.length,
        }}
        todaySalesPiasters={board.todaySalesPiasters}
      />

      <AlertBanner order={oldestUnaccepted ?? null} onOpenOrder={openOrder} />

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

      {state.notice ? (
        <p className={styles.cardMeta} role="status">
          {t(state.notice)}
        </p>
      ) : null}

      <div className={`${styles.board} ${showOut ? styles.boardOut : ''}`}>
        {columns.map((column) => (
          <BoardColumn
            key={column.status}
            titleKey={column.titleKey}
            emptyKey={column.emptyKey}
            plainKey={column.plainKey}
            orders={byStatus[column.status]}
            pending={pending}
            prepDefaultMinutes={prepDefaultMinutes}
            urgentSeconds={urgentSeconds}
            readyColumn={column.status === 'ready'}
            onAccept={state.accept}
            onReject={state.reject}
            onMarkReady={state.markReady}
            onAdvance={state.advance}
            onCallRider={(partId) => callRider(partId)}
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
