'use client';

import type { ReactNode } from 'react';
import { AreaChart, type ChartPoint } from '@/components/charts/AreaChart';
import { BarList, type BarItem } from '@/components/charts/BarList';
import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { PriceLabel } from '@/components/ui/PriceLabel';
import { useI18n } from '@/i18n';
import { downloadCsv } from '@/lib/csv';
import { formatAmountFromPiasters, formatCount, formatDate, formatDay } from '@/lib/format';
import { SectionLead } from '../../../admin-growth/presentation/components/SectionLead';
import { overviewCsv } from '../../domain/overview-csv';
import type { AdminOverviewState } from '../useAdminOverview';
import {
  overviewBestWorst,
  overviewDaysOldestFirst,
  overviewLead,
  type PlainFormat,
} from '../plain-overview';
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

  const moneyText = (piasters: number) =>
    t('admin.overview.egp', { value: formatAmountFromPiasters(piasters, locale) });
  const plain: PlainFormat = { money: moneyText, count: (value) => formatCount(value, locale) };
  const days = overviewDaysOldestFirst(state.overview);
  const points: ChartPoint[] = days.map((row) => ({
    label: formatDay(row.day, locale),
    value: row.placed,
    secondary: row.delivered,
  }));
  const salesBars: BarItem[] = days
    .filter((row) => row.salesPiasters > 0)
    .map((row) => ({ id: row.day, label: formatDate(row.day, locale), value: row.salesPiasters }))
    .sort((a, b) => b.value - a.value);

  return (
    <div className={styles.page}>
      <p className={styles.note}>{t('admin.overview.subtitle', { date: formatDate(today.day, locale) })}</p>

      <SectionLead
        lead={overviewLead(state.overview, plain)}
        names={overviewBestWorst(state.overview, (day) => formatDate(day, locale), plain)}
        means={t('admin.plain.overview.means')}
      />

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

        <h3 className={styles.subTitle}>{t('admin.plain.overview.chartOrders')}</h3>
        {points.length > 1 ? (
          <AreaChart
            points={points}
            primaryName={t('admin.overview.colPlaced')}
            secondaryName={t('admin.overview.colDelivered')}
            formatValue={(value) => formatCount(value, locale)}
          />
        ) : (
          <p className={styles.note}>{t('admin.plain.overview.chartEmpty')}</p>
        )}

        <h3 className={styles.subTitle}>{t('admin.plain.overview.chartSales')}</h3>
        <BarList items={salesBars} formatValue={moneyText} emptyLabel={t('admin.plain.overview.chartEmpty')} />

        <details className={styles.details}>
          <summary className={styles.detailsSummary}>{t('admin.charts.details')}</summary>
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
        </details>
      </section>
    </div>
  );
}
