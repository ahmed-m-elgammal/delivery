'use client';

import { InsightCard } from '@/components/insight/Insight';
import { Route } from '@/components/ui/Route';
import { AppStaleBanner } from '@/components/ui/AppStaleBanner';
import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { Pill } from '@/components/ui/Pill';
import { vendorLabel } from '../../../admin-orders/domain/orders';
import { useNow } from '@/features/orders/presentation/useNow';
import { useI18n } from '@/i18n';
import { formatCount, minutesSince } from '@/lib/format';
import {
  boardCounts,
  boardLateCount,
  boardLateLine,
  columnPlainKey,
  longestWaiting,
  unplacedPlainKey,
} from '../plain-board';

import { useState, type CSSProperties } from 'react';
import { boardLead } from '../../../admin-ops/domain/counts-copy';
import { Skeleton } from '@/components/ui/Skeleton';
import layout from '@/components/ui/layout.module.css';
import { BoardCard } from './BoardCard';
import { BoardDetail } from './BoardDetail';
import type { AdminBoardState } from '../useAdminBoard';
import styles from './board.module.css';

/** The elapsed minute count only needs a tick every few seconds. */
const CLOCK_TICK_MS = 15_000;

export function BoardView({ state }: { state: AdminBoardState }) {
  const { t, locale } = useI18n();
  const now = useNow(CLOCK_TICK_MS);
  const [openId, setOpenId] = useState<string | null>(null);

  if (state.status === 'error') {
    return (
      <div className={layout.page}>
        <EmptyState
          title={t('admin.board.error')}
          hint={t('admin.board.errorHint')}
          action={
            <Button variant="secondary" onClick={state.reload}>
              {t('common.retry')}
            </Button>
          }
        />
      </div>
    );
  }
  if (state.status === 'loading') {
    return (
      <div className={layout.page}>
        <Skeleton lines={2} />
        <Skeleton lines={4} title={false} />
      </div>
    );
  }

  const { columns, unplaced } = state.layout;
  const stages = boardCounts(state.layout);
  const stageBars = stages.map((stage) => ({
    id: stage.code,
    label: t(stage.labelKey),
    value: stage.count,
  }));
  const longest = longestWaiting(state.layout);
  const late = state.late;
  const hasLate = (rows: readonly { code: string }[]) =>
    late === null ? undefined : rows.some((row) => late.has(row.code));
  const lateCount = boardLateCount(state.layout, late ?? new Map());
  const lateLine = boardLateLine(t, locale, lateCount);
  const openRow =
    openId === null
      ? null
      : [...columns.flatMap((column) => column.rows), ...unplaced].find((row) => row.id === openId) ?? null;
  const connectionKey = `admin.board.connection.${state.connection}`;

  return (
    <div className={layout.page}>
      {state.stale ? <AppStaleBanner /> : null}

      <InsightCard
        title={t('admin.plain.board.summaryTitle')}
        meta={
          lateLine
            ? `${boardLead(t, locale, state.openCount, stages)} ${lateLine}`
            : boardLead(t, locale, state.openCount, stages)
        }
        actions={<Pill tone={state.connection === 'live' ? 'success' : 'warning'} dot>{t(connectionKey)}</Pill>}
      >
        {longest ? (
          <p className={styles.longest}>
            {t('admin.plain.board.longest', {
              code: longest.code,
              vendor: vendorLabel(longest, locale),
              minutes: formatCount(minutesSince(longest.placedAt, now), locale),
            })}
          </p>
        ) : null}
        {/* the stages an order passes through, as the route they are: the count
            at each stop rides on the line instead of sitting in a bar chart */}
        <Route
          orientation="horizontal"
          label={t('admin.plain.board.byStage')}
          stops={stageBars.map((stage) => ({
            id: stage.id,
            label: stage.label,
            value: formatCount(stage.value, locale),
          }))}
        />
      </InsightCard>

      {state.openCount === 0 ? (
        <EmptyState title={t('admin.board.empty')} hint={t('admin.board.emptyHint')} />
      ) : (
        <div
          className={styles.board}
          style={{ '--board-columns': columns.length + (unplaced.length > 0 ? 1 : 0) } as CSSProperties}
        >
          {columns.map(({ step, rows }) => (
            <section key={step.code} className={styles.column}>
              <header className={styles.columnHeader}>
                <h2 className={styles.columnTitle}>{t(step.labelKey)}</h2>
                <span className={styles.columnCount}>{formatCount(rows.length, locale)}</span>
                {(() => {
                  const key = columnPlainKey(step, rows.length, hasLate(rows));
                  return key === null ? null : <p className={styles.columnPlain}>{t(key)}</p>;
                })()}
              </header>
              {rows.length === 0 ? (
                <p className={styles.columnEmpty}>{t('admin.board.columnEmpty')}</p>
              ) : (
                <ul className={styles.cards}>
                  {rows.map((row) => (
                    <li key={row.id}>
                    <BoardCard
                      row={row}
                      steps={state.steps}
                      now={now}
                      late={late ? late.get(row.code) : undefined}
                      onOpen={setOpenId}
                    />
                  </li>
                  ))}
                </ul>
              )}
            </section>
          ))}
          {unplaced.length > 0 ? (
            <section className={styles.column}>
              <header className={styles.columnHeader}>
                <h2 className={styles.columnTitle}>{t('admin.board.otherStatus')}</h2>
                <span className={styles.columnCount}>{formatCount(unplaced.length, locale)}</span>
                {(() => {
                  const key = unplacedPlainKey(unplaced.length, hasLate(unplaced));
                  return key === null ? null : <p className={styles.columnPlain}>{t(key)}</p>;
                })()}
              </header>
              <ul className={styles.cards}>
                {unplaced.map((row) => (
                  <li key={row.id}>
                    <BoardCard
                      row={row}
                      steps={state.steps}
                      now={now}
                      late={late ? late.get(row.code) : undefined}
                      onOpen={setOpenId}
                    />
                  </li>
                ))}
              </ul>
            </section>
          ) : null}
        </div>
      )}
      {openRow ? (
        <BoardDetail
          row={openRow}
          steps={state.steps}
          now={now}
          actions={state.actions}
          onClose={() => setOpenId(null)}
        />
      ) : null}
    </div>
  );
}
