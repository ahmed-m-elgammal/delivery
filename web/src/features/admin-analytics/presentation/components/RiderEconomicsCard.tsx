'use client';

import { EmptyState } from '@/components/ui/EmptyState';
import { PriceLabel } from '@/components/ui/PriceLabel';
import { useI18n } from '@/i18n';
import { formatCount } from '@/lib/format';
import type { RiderEconomics } from '../../domain/analytics';
import styles from './analytics.module.css';

/** Q8: what each platform rider collected, earned and cost the platform. */
export function RiderEconomicsCard({ economics }: { economics: RiderEconomics }) {
  const { t, locale } = useI18n();

  return (
    <section className={styles.card}>
      <header className={styles.cardHead}>
        <h2 className={styles.cardTitle}>{t('admin.analytics.riders.title')}</h2>
        <span className={styles.cardMeta}>{t(`admin.analytics.period.${economics.period}`)}</span>
      </header>
      <p className={styles.note}>{t('admin.analytics.riders.note')}</p>

      {economics.riders.length === 0 ? (
        <EmptyState title={t('admin.analytics.riders.empty')} hint={t('admin.analytics.riders.emptyHint')} />
      ) : (
        <div className={styles.tableWrap}>
          <table className={styles.table}>
            <thead>
              <tr>
                <th scope="col">{t('admin.analytics.riders.colRider')}</th>
                <th scope="col">{t('admin.analytics.riders.colDeliveries')}</th>
                <th scope="col">{t('admin.analytics.riders.colFeeOrders')}</th>
                <th scope="col">{t('admin.analytics.riders.colFees')}</th>
                <th scope="col">{t('admin.analytics.riders.colEarnings')}</th>
                <th scope="col">{t('admin.analytics.riders.colCommission')}</th>
                <th scope="col">{t('admin.analytics.riders.colAvgFee')}</th>
                <th scope="col">{t('admin.analytics.riders.colAvgEarning')}</th>
                <th scope="col">{t('admin.analytics.riders.colCashHeld')}</th>
              </tr>
            </thead>
            <tbody>
              {economics.riders.map((rider) => (
                <tr key={rider.riderId}>
                  <th scope="row">{rider.name}</th>
                  <td>{formatCount(rider.deliveries, locale)}</td>
                  <td>{formatCount(rider.feeOrders, locale)}</td>
                  <td><PriceLabel piasters={rider.feesCollectedPiasters} /></td>
                  <td><PriceLabel piasters={rider.earningsPiasters} /></td>
                  <td><PriceLabel piasters={rider.commissionPiasters} /></td>
                  <td><PriceLabel piasters={rider.avgFeePiasters} /></td>
                  <td><PriceLabel piasters={rider.avgEarningPiasters} /></td>
                  <td><PriceLabel piasters={rider.cashHeldPiasters} /></td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
    </section>
  );
}
