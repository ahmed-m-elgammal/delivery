'use client';

import { BarList, type BarItem } from '@/components/charts/BarList';
import { EmptyState } from '@/components/ui/EmptyState';
import { PriceLabel } from '@/components/ui/PriceLabel';
import { useI18n } from '@/i18n';
import { formatCount } from '@/lib/format';
import { countNoun } from '../../../admin-ops/domain/counts-copy';
import { SectionLead } from '../../../admin-growth/presentation/components/SectionLead';
import type { RiderEconomics } from '../../domain/analytics';
import { moneyText, plainFormat } from '../cell-text';
import { ridersLead } from '../plain-analytics';
import styles from './analytics.module.css';

/** Q8: what each platform rider collected, earned and cost the platform. */
export function RiderEconomicsCard({ economics }: { economics: RiderEconomics }) {
  const { t, locale } = useI18n();
  const fmt = plainFormat(t, locale);
  const earners: BarItem[] = [...economics.riders]
    .sort((a, b) => b.earningsPiasters - a.earningsPiasters)
    .slice(0, 8)
    .map((rider) => ({
      id: rider.riderId,
      label: rider.name,
      value: rider.earningsPiasters,
      note: t('admin.analytics.riders.deliveriesNote', {
        deliveries: countNoun(t, locale, rider.deliveries, 'delivery'),
      }),
    }));

  return (
    <section className={styles.card}>
      <header className={styles.cardHead}>
        <h2 className={styles.cardTitle}>{t('admin.analytics.riders.title')}</h2>
        <span className={styles.cardMeta}>{t(`admin.analytics.period.${economics.period}`)}</span>
      </header>

      {economics.riders.length === 0 ? (
        <EmptyState title={t('admin.analytics.riders.empty')} hint={t('admin.analytics.riders.emptyHint')} />
      ) : (
        <>
          <SectionLead lead={ridersLead(economics, fmt, t, locale)} means={t('admin.plain.analytics.riders.means')} />
          <h3 className={styles.subTitle}>{t('admin.analytics.riders.earnersTitle')}</h3>
          <BarList
            items={earners}
            formatValue={(value) => moneyText(value, t, locale)}
            emptyLabel={t('admin.analytics.riders.empty')}
          />
        </>
      )}

      <details className={styles.details}>
        <summary className={styles.detailsSummary}>{t('admin.charts.details')}</summary>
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
        <p className={styles.note}>{t('admin.analytics.riders.note')}</p>
      </details>
    </section>
  );
}
