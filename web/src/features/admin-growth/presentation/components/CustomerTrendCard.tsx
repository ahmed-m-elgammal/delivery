'use client';

import { AreaChart, type ChartPoint } from '@/components/charts/AreaChart';
import { DeltaBadge } from '@/components/charts/DeltaBadge';
import { EmptyState } from '@/components/ui/EmptyState';
import { useI18n } from '@/i18n';
import { formatDay } from '@/lib/format';
import { trendIsEmpty, type CustomerTrend } from '../../domain/growth';
import { percentChange } from '../../domain/previous-compare';
import { moneyText, rateText, countText, plainFormat, percentFormat } from '../cell-text';
import { trendLead } from '../plain-text';
import { KpiTile } from './KpiTile';
import { SectionLead } from './SectionLead';
import styles from './growth.module.css';

/** Q12 and Q13: new and repeat customers, order value, orders per customer. */
export function CustomerTrendCard({ trend }: { trend: CustomerTrend }) {
  const { t, locale } = useI18n();
  const fmt = plainFormat(t, locale);
  const percent = percentFormat(t, locale);
  const before = trend.previous;

  if (trendIsEmpty(trend)) {
    return (
      <section className={styles.card}>
        <header className={styles.cardHead}>
          <h2 className={styles.cardTitle}>{t('admin.growth.trend.title')}</h2>
        </header>
        <EmptyState title={t('admin.growth.trend.empty')} hint={t('admin.growth.trend.emptyHint')} />
      </section>
    );
  }

  const { totals, byDay } = trend;
  const chronological = [...byDay].reverse();
  const points: ChartPoint[] = chronological.map((row) => ({
    label: formatDay(row.day, locale),
    value: row.orders,
    secondary: row.customers,
  }));

  return (
    <section className={styles.card}>
      <header className={styles.cardHead}>
        <h2 className={styles.cardTitle}>{t('admin.growth.trend.title')}</h2>
        <span className={styles.cardMeta}>{t('admin.growth.visual.vsPrior')}</span>
      </header>

      <SectionLead lead={trendLead(trend, fmt)} means={t('admin.plain.trend.means')} />

      <div className={styles.tiles}>
        <KpiTile
          label={t('admin.growth.trend.new')}
          value={countText(totals.newCustomers, locale)}
          hint={t('admin.growth.trend.customers', { count: fmt.countNoun(totals.customers, 'customer') })}
          delta={
            <DeltaBadge
              change={percentChange(totals.newCustomers, before?.totals.newCustomers ?? null)}
              goodWhen="up"
              formatChange={percent}
            />
          }
        />
        <KpiTile
          label={t('admin.growth.trend.repeat30')}
          value={rateText(totals.repeatRate30d, t, locale)}
          hint={t('admin.growth.trend.repeat60', { value: rateText(totals.repeatRate60d, t, locale) })}
          delta={
            <DeltaBadge
              change={percentChange(totals.repeatRate30d, before?.totals.repeatRate30d ?? null)}
              goodWhen="up"
              formatChange={percent}
            />
          }
        />
        <KpiTile
          label={t('admin.growth.trend.aov')}
          value={moneyText(totals.aovPiasters, t, locale)}
          hint={t('admin.growth.trend.aovFee', { value: moneyText(totals.aovWithFeePiasters, t, locale) })}
          delta={
            <DeltaBadge
              change={percentChange(totals.aovPiasters, before?.totals.aovPiasters ?? null)}
              goodWhen="up"
              formatChange={percent}
            />
          }
        />
      </div>

      <AreaChart
        points={points}
        primaryName={t('admin.growth.visual.ordersByDay')}
        secondaryName={t('admin.growth.visual.customersByDay')}
        formatValue={(value) => countText(value, locale)}
      />
      {totals.newOpen30d > 0 ? (
        <p className={styles.note}>
          {t('admin.growth.trend.openWindow', { count: fmt.countNoun(totals.newOpen30d, 'customerNew') })}
        </p>
      ) : null}

      <details className={styles.details}>
        <summary className={styles.detailsSummary}>{t('admin.charts.details')}</summary>
        <div className={styles.tableWrap}>
          <table className={styles.table}>
            <thead>
              <tr>
                <th scope="col">{t('admin.growth.trend.colDay')}</th>
                <th scope="col">{t('admin.growth.trend.colOrders')}</th>
                <th scope="col">{t('admin.growth.trend.colCustomers')}</th>
                <th scope="col">{t('admin.growth.trend.colNew')}</th>
                <th scope="col">{t('admin.growth.trend.colRepeatOrders')}</th>
                <th scope="col">{t('admin.growth.trend.colAov')}</th>
                <th scope="col">{t('admin.growth.trend.colPerActive')}</th>
              </tr>
            </thead>
            <tbody>
              {byDay.map((row) => (
                <tr key={row.day}>
                  <th scope="row">{formatDay(row.day, locale)}</th>
                  <td>{countText(row.orders, locale)}</td>
                  <td>{countText(row.customers, locale)}</td>
                  <td>{countText(row.newCustomers, locale)}</td>
                  <td>{countText(row.repeatOrders, locale)}</td>
                  <td>{moneyText(row.aovPiasters, t, locale)}</td>
                  <td>{countText(row.ordersPerActive, locale)}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </details>
    </section>
  );
}
