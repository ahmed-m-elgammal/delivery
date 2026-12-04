'use client';

import { EmptyState } from '@/components/ui/EmptyState';
import { useI18n } from '@/i18n';
import { formatDay } from '@/lib/format';
import { trendIsEmpty, type CustomerTrend } from '../../domain/growth';
import { moneyText, rateText, countText } from '../cell-text';
import styles from './growth.module.css';

/** Q12 and Q13: new and repeat customers, order value, orders per customer. */
export function CustomerTrendCard({ trend }: { trend: CustomerTrend }) {
  const { t, locale } = useI18n();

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

  const { totals } = trend;

  return (
    <section className={styles.card}>
      <header className={styles.cardHead}>
        <h2 className={styles.cardTitle}>{t('admin.growth.trend.title')}</h2>
      </header>
      <div className={styles.tiles}>
        <div className={styles.tile}>
          <span className={styles.tileLabel}>{t('admin.growth.trend.new')}</span>
          <span className={styles.tileValue}>{countText(totals.newCustomers, locale)}</span>
          <span className={styles.tileHint}>
            {t('admin.growth.trend.customers', { count: countText(totals.customers, locale) })}
          </span>
        </div>
        <div className={styles.tile}>
          <span className={styles.tileLabel}>{t('admin.growth.trend.repeat30')}</span>
          <span className={styles.tileValue}>{rateText(totals.repeatRate30d, t, locale)}</span>
          <span className={styles.tileHint}>
            {t('admin.growth.trend.repeat60', { value: rateText(totals.repeatRate60d, t, locale) })}
          </span>
        </div>
        <div className={styles.tile}>
          <span className={styles.tileLabel}>{t('admin.growth.trend.aov')}</span>
          <span className={styles.tileValue}>{moneyText(totals.aovPiasters, t, locale)}</span>
          <span className={styles.tileHint}>
            {t('admin.growth.trend.aovFee', { value: moneyText(totals.aovWithFeePiasters, t, locale) })}
          </span>
        </div>
      </div>
      {totals.newOpen30d > 0 ? (
        <p className={styles.note}>
          {t('admin.growth.trend.openWindow', { count: countText(totals.newOpen30d, locale) })}
        </p>
      ) : null}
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
            {trend.byDay.map((row) => (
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
    </section>
  );
}
