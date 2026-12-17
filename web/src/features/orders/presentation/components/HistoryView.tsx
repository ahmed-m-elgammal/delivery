'use client';

import { AppStaleBanner } from '@/components/ui/AppStaleBanner';
import { BidiText } from '@/components/ui/BidiText';
import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { Pill, type Tone } from '@/components/ui/Pill';
import { PriceLabel } from '@/components/ui/PriceLabel';
import { IconReceipt } from '@/components/ui/icons';
import { useI18n } from '@/i18n';
import { formatClock, formatCount, formatDate } from '@/lib/format';
import { cashAtBranch, type HistoryRow, type HistoryState } from '../../domain/history';
import { isFiltering } from '../../domain/history-filter';
import { HistoryFilters } from './HistoryFilters';
import type { OrderHistoryState } from '../useOrderHistory';
import styles from './history.module.css';

const STATE_KEY: Record<HistoryState, string> = {
  done: 'history.state.done',
  lost: 'history.state.lost',
  new: 'order.newChip',
  preparing: 'order.preparingChip',
  ready: 'order.readyChip',
  out: 'order.chipOnTheWay',
};

// A refused part is lost money, and the pill says which kind of loss it was: a
// vendor reading their refused food filed identically to a cancel is the same
// lie the rider history told. The bucket stays 'lost' so the counts and the
// filter do not move; only the word changes.
const REFUSED_KEY = 'history.state.refused';

const STATE_TONE: Record<HistoryState, Tone> = {
  done: 'success',
  lost: 'error',
  new: 'warning',
  preparing: 'neutral',
  ready: 'success',
  out: 'primary',
};

function Row({ row }: { row: HistoryRow }) {
  const { t, locale } = useI18n();
  return (
    <tr>
      <td className={styles.number}>
        #{row.number}
        {row.note ? <BidiText className={styles.rowNote}>{row.note}</BidiText> : null}
      </td>
      <td>{formatClock(row.placedAt, locale)}</td>
      <td>
        <Pill tone={STATE_TONE[row.state]}>
          {t(row.statusCode === 'refused' ? REFUSED_KEY : STATE_KEY[row.state])}
        </Pill>
      </td>
      <td>{t(row.fulfilment === 'pickup' ? 'history.pickup' : 'history.delivery')}</td>
      <td>{formatCount(row.itemCount, locale)}</td>
      <td className={styles.money}>
        <PriceLabel piasters={row.totalPiasters} />
      </td>
      <td>{t(row.cashHolder === 'vendor' ? 'history.cashVendor' : 'history.cashRider')}</td>
    </tr>
  );
}

function Tile({ label, hint, children }: { label: string; hint?: string; children: React.ReactNode }) {
  return (
    <div className={styles.tile}>
      <span className={styles.tileLabel}>{label}</span>
      <span className={styles.tileValue}>{children}</span>
      {hint ? <span className={styles.tileHint}>{hint}</span> : null}
    </div>
  );
}

export function HistoryView({ state }: { state: OrderHistoryState }) {
  const { t, locale } = useI18n();
  const { data, loading, error } = state;
  const today = data ? data.day : state.day;

  return (
    <div className={styles.page}>
      <p className={styles.subtitle}>{t('history.subtitle')}</p>

      {state.stale ? <AppStaleBanner /> : null}

      <div className={styles.dayBar}>
        <Button variant="secondary" onClick={() => state.step(-1)}>
          {t('history.previousDay')}
        </Button>
        <span className={styles.dayLabel}>
          {state.period === 'week'
            ? t('history.weekEnding', { day: formatDate(state.day, locale) })
            : formatDate(state.day, locale)}
        </span>
        <Button variant="secondary" onClick={() => state.step(1)}>
          {t('history.nextDay')}
        </Button>
        <Button variant="ghost" onClick={state.goToday}>
          {t('history.backToToday')}
        </Button>
      </div>

      <HistoryFilters state={state} />

      {/* a failure with no day on screen is the error state; with a day on
          screen the banner above says the day may be old */}
      {error && !data ? (
        <div className={styles.errorBar} role="alert">
          <span>{t('history.loadError')}</span>
          <Button variant="ghost" onClick={state.reload}>
            {t('common.retry')}
          </Button>
        </div>
      ) : null}

      {loading && !data ? <p className={styles.subtitle}>{t('common.loading')}</p> : null}

      {data ? (
        <>
          <section className={styles.tiles} aria-label={t('history.title')}>
            <Tile label={t('history.orders')}>{formatCount(data.totals.orders, locale)}</Tile>
            <Tile label={t('history.sold')}>
              <PriceLabel piasters={data.totals.soldPiasters} />
            </Tile>
            <Tile label={t('history.cashAtBranch')} hint={t('history.cashHint')}>
              <PriceLabel piasters={cashAtBranch(data.totals)} />
            </Tile>
            <Tile label={t('history.open')}>
              <PriceLabel piasters={data.totals.openPiasters} />
            </Tile>
            <Tile label={t('history.lost')}>
              <PriceLabel piasters={data.totals.lostPiasters} />
            </Tile>
          </section>

          {state.rows.length === 0 ? (
            <EmptyState
              title={isFiltering(state.filter) ? t('history.noMatch') : t('history.empty')}
              hint={isFiltering(state.filter) ? t('history.noMatchHint') : t('history.emptyHint')}
              icon={<IconReceipt size="sm" />}
            />
          ) : (
            <div className={styles.tableWrap}>
              <table className={styles.table}>
                <thead>
                  <tr>
                    <th scope="col">{t('history.column.order')}</th>
                    <th scope="col">{t('history.column.time')}</th>
                    <th scope="col">{t('history.column.state')}</th>
                    <th scope="col">{t('history.column.kind')}</th>
                    <th scope="col">{t('history.column.items')}</th>
                    <th scope="col">{t('history.column.total')}</th>
                    <th scope="col">{t('history.column.cash')}</th>
                  </tr>
                </thead>
                <tbody>
                  {state.rows.map((row) => (
                    <Row key={row.partId} row={row} />
                  ))}
                </tbody>
              </table>
            </div>
          )}
        </>
      ) : null}

      <p className={styles.footNote}>
        {t('history.dayNote', { day: formatDate(today, locale) })}
      </p>
    </div>
  );
}
