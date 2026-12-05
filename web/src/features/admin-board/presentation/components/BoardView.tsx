'use client';

import { BarList } from '@/components/charts/BarList';
import { InsightCard, InsightLead } from '@/components/insight/Insight';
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
      <div className={styles.page}>
        <EmptyState title={t('admin.board.error')} hint={t('admin.board.errorHint')} />
        <Button variant="secondary" onClick={state.reload}>
          {t('common.retry')}
        </Button>
      </div>
    );
  }
  if (state.status === 'loading') {
    return (
      <div className={styles.page}>
        <p className={styles.note}>{t('common.loading')}</p>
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
    <div className={styles.page}>
      <div className={styles.topline}>
        <p className={styles.note}>{t('admin.board.subtitle')}</p>
        <Pill tone={state.connection === 'live' ? 'success' : 'warning'}>{t(connectionKey)}</Pill>
      </div>

      {state.stale ? <AppStaleBanner /> : null}

      <InsightCard title={t('admin.plain.board.summaryTitle')}>
        <InsightLead
          lead={
            lateLine
              ? `${boardLead(t, locale, state.openCount, stages)} ${lateLine}`
              : boardLead(t, locale, state.openCount, stages)
          }
          names={
            longest
              ? t('admin.plain.board.longest', {
                  code: longest.code,
                  vendor: vendorLabel(longest, locale),
                  minutes: formatCount(minutesSince(longest.placedAt, now), locale),
                })
              : null
          }
          means={t('admin.plain.board.means')}
        />
        <h3 className={styles.subTitle}>{t('admin.plain.board.byStage')}</h3>
        <BarList
          items={stageBars}
          formatValue={(value) => formatCount(value, locale)}
          emptyLabel={t('admin.board.empty')}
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
                {rows.length === 0 ? null : (
                  <p className={styles.columnPlain}>
                    {(() => {
                      const key = columnPlainKey(step, hasLate(rows));
                      return key === null ? null : t(key, { stage: t(step.labelKey) });
                    })()}
                  </p>
                )}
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
                  const key = unplacedPlainKey(hasLate(unplaced));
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
