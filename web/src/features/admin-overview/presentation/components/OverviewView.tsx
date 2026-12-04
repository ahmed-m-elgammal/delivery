'use client';

import type { ReactNode } from 'react';
import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { PriceLabel } from '@/components/ui/PriceLabel';
import { useI18n } from '@/i18n';
import { downloadCsv } from '@/lib/csv';
import { formatCount, formatDate } from '@/lib/format';
import { overviewCsv } from '../../domain/overview-csv';
import type { AdminOverviewState } from '../useAdminOverview';
import styles from './overview.module.css';

function Tile({ label, hint, children }: { label: string; hint: string; children: ReactNode }) {
  return (
    <div className={styles.tile}>
      <span className={styles.tileLabel}>{label}</span>
      <span className={styles.tileValue}>{children}</span>
      <span className={styles.tileHint}>{hint}</span>
    </div>
  );
}

export function OverviewView({ state }: { state: AdminOverviewState }) {
  const { t, locale } = useI18n();

  if (state.status === 'loading') {
    return (
      <div className={styles.page}>
        <p className={styles.note}>{t('common.loading')}</p>
      </div>
    );
  }
  if (state.status === 'error') {
    return (
      <div className={styles.page}>
        <EmptyState title={t('admin.overview.error')} hint={t('admin.overview.errorHint')} />
        <Button variant="secondary" onClick={state.reload}>
          {t('common.retry')}
        </Button>
      </div>
    );
  }

  const { today, recentDays, commissionPct } = state.overview;
  const hasOrders = recentDays.some((day) => day.placed > 0);
  if (!hasOrders) {
    return (
      <div className={styles.page}>
        <EmptyState title={t('admin.overview.empty')} hint={t('admin.overview.emptyHint')} />
      </div>
    );
  }

  return (
    <div className={styles.page}>
      <p className={styles.note}>{t('admin.overview.subtitle', { date: formatDate(today.day, locale) })}</p>

      <section className={styles.tiles} aria-label={t('admin.overview.todayTitle')}>
        <Tile label={t('admin.overview.placed')} hint={t('admin.overview.placedHint')}>
          {formatCount(today.placed, locale)}
        </Tile>
        <Tile label={t('admin.overview.open')} hint={t('admin.overview.openHint')}>
          {formatCount(today.open, locale)}
        </Tile>
        <Tile label={t('admin.overview.lost')} hint={t('admin.overview.lostHint')}>
          {formatCount(today.lost, locale)}
        </Tile>
        <Tile label={t('admin.overview.sales')} hint={t('admin.overview.salesHint')}>
          <PriceLabel piasters={today.salesPiasters} />
        </Tile>
        <Tile label={t('admin.overview.fees')} hint={t('admin.overview.feesHint')}>
          <PriceLabel piasters={today.feesPiasters} />
        </Tile>
        <Tile
          label={t('admin.overview.income')}
          hint={t('admin.overview.incomeHint', { pct: formatCount(commissionPct, locale) })}
        >
          <PriceLabel piasters={today.incomePiasters} />
        </Tile>
      </section>

      <section className={styles.card}>
        <h2 className={styles.cardTitle}>{t('admin.overview.recentTitle')}</h2>
        <div className={styles.tableWrap}>
          <table className={styles.table}>
            <thead>
              <tr>
                <th scope="col">{t('admin.overview.colDay')}</th>
                <th scope="col">{t('admin.overview.colPlaced')}</th>
                <th scope="col">{t('admin.overview.colDelivered')}</th>
                <th scope="col">{t('admin.overview.colSales')}</th>
                <th scope="col">{t('admin.overview.colIncome')}</th>
              </tr>
            </thead>
            <tbody>
              {recentDays.map((day) => (
                <tr key={day.day}>
                  <th scope="row">{formatDate(day.day, locale)}</th>
                  <td>{formatCount(day.placed, locale)}</td>
                  <td>{formatCount(day.delivered, locale)}</td>
                  <td>
                    <PriceLabel piasters={day.salesPiasters} />
                  </td>
                  <td>
                    <PriceLabel piasters={day.incomePiasters} />
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
        <Button
          variant="secondary"
          onClick={() =>
            downloadCsv(
              `marketak-overview-${today.day}.csv`,
              overviewCsv(state.overview, [
                t('admin.overview.csv.day'),
                t('admin.overview.csv.placed'),
                t('admin.overview.csv.open'),
                t('admin.overview.csv.delivered'),
                t('admin.overview.csv.lost'),
                t('admin.overview.csv.sales'),
                t('admin.overview.csv.fees'),
                t('admin.overview.csv.income'),
              ]),
            )
          }
        >
          {t('admin.overview.csv.download')}
        </Button>
        <p className={styles.swipeHint}>{t('admin.overview.swipeHint')}</p>
        <p className={styles.hint}>{t('admin.overview.rulesHint')}</p>
      </section>
    </div>
  );
}
