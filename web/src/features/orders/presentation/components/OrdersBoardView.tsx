'use client';

import { useState } from 'react';
import { AppStaleBanner } from '@/components/ui/AppStaleBanner';
import { Button } from '@/components/ui/Button';
import { IconAlert, IconRefresh } from '@/components/ui/icons';
import { useBranchStatus } from '@/features/hours/presentation/BranchStatusProvider';
import { useI18n } from '@/i18n';
import type { OrderStatus } from '../../domain/types';
import { BoardColumn } from './BoardColumn';
import { RefusedSection } from './RefusedSection';
import { StatTiles } from './StatTiles';
import type { OrdersBoardState } from '../useOrdersBoard';
import styles from './orders.module.css';

const COLUMNS: Array<{ status: OrderStatus; titleKey: string; emptyKey: string }> = [
  { status: 'new', titleKey: 'board.columnNew', emptyKey: 'board.emptyNew' },
  { status: 'preparing', titleKey: 'board.columnPreparing', emptyKey: 'board.emptyPreparing' },
  { status: 'ready', titleKey: 'board.columnReady', emptyKey: 'board.emptyReady' },
  // only a vendor that delivers with its own riders ever fills this one, so it
  // appears when the first part goes out and leaves when the last one lands
  { status: 'out', titleKey: 'board.columnOut', emptyKey: 'board.emptyOut' },
];

interface OrdersBoardViewProps {
  state: OrdersBoardState;
  /** Settings the cards read: the alert window's urgent point and the prep default. */
  urgentSeconds: number;
  prepDefaultMinutes: number;
}

export function OrdersBoardView({ state, urgentSeconds, prepDefaultMinutes }: OrdersBoardViewProps) {
  const { t, locale } = useI18n();
  const { paused, pausedUntilClock } = useBranchStatus();
  const [notice, setNotice] = useState<string | null>(null);
  const { board, byStatus, pending } = state;

  const showOut = byStatus.out.length > 0;
  const columns = showOut ? COLUMNS : COLUMNS.filter((column) => column.status !== 'out');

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
      {state.stale ? <AppStaleBanner /> : null}

      {/* the pause is the most important fact about this queue: it says why
          nothing is coming in, and when orders come back */}
      {paused ? (
        <p className={styles.pausedHead} role="status">
          <IconAlert size="sm" />
          <span>
            {pausedUntilClock ? t('topbar.pauseUntil', { time: pausedUntilClock }) : t('vendor.pausedNotice')}
          </span>
        </p>
      ) : null}

      <StatTiles
        counts={{
          new: byStatus.new.length,
          preparing: byStatus.preparing.length,
          ready: byStatus.ready.length,
        }}
        todaySalesPiasters={board.todaySalesPiasters}
      />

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

      <RefusedSection parts={board.refused} />

      {notice ? (
        <p className={styles.cardMeta} role="status">
          {notice}
        </p>
      ) : null}

    </div>
  );
}
