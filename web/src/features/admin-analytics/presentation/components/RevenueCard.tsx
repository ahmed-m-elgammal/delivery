'use client';

import { PriceLabel } from '@/components/ui/PriceLabel';
import { useI18n } from '@/i18n';
import { formatCount, formatDate } from '@/lib/format';
import type { Revenue } from '../../domain/analytics';
import styles from './analytics.module.css';

/** Q2: what the platform kept in the window, and what is missing from that number. */
export function RevenueCard({ revenue }: { revenue: Revenue }) {
  const { t, locale } = useI18n();

  return (
    <section className={styles.card}>
      <header className={styles.cardHead}>
        <h2 className={styles.cardTitle}>{t('admin.analytics.revenue.title')}</h2>
        <span className={styles.cardMeta}>{t(`admin.analytics.period.${revenue.period}`)}</span>
      </header>

      <div className={styles.tiles}>
        <div className={styles.tile}>
          <span className={styles.tileLabel}>{t('admin.analytics.revenue.net')}</span>
          <span className={styles.tileValue}><PriceLabel piasters={revenue.netPiasters} /></span>
          <span className={styles.tileHint}>{t('admin.analytics.revenue.netHint')}</span>
        </div>
        <div className={styles.tile}>
          <span className={styles.tileLabel}>{t('admin.analytics.revenue.commission')}</span>
          <span className={styles.tileValue}><PriceLabel piasters={revenue.commissionPiasters} /></span>
          <span className={styles.tileHint}>{t('admin.analytics.revenue.commissionHint')}</span>
        </div>
        <div className={styles.tile}>
          <span className={styles.tileLabel}>{t('admin.analytics.revenue.promo')}</span>
          <span className={styles.tileValue}><PriceLabel piasters={revenue.promoCostPiasters} /></span>
          <span className={styles.tileHint}>{t('admin.analytics.revenue.promoHint')}</span>
        </div>
        <div className={styles.tile}>
          <span className={styles.tileLabel}>{t('admin.analytics.revenue.fees')}</span>
          <span className={styles.tileValue}><PriceLabel piasters={revenue.deliveryFeesPiasters} /></span>
          <span className={styles.tileHint}>{t('admin.analytics.revenue.feesHint')}</span>
        </div>
        <div className={styles.tile}>
          <span className={styles.tileLabel}>{t('admin.analytics.revenue.earnings')}</span>
          <span className={styles.tileValue}><PriceLabel piasters={revenue.riderEarningsPiasters} /></span>
          <span className={styles.tileHint}>{t('admin.analytics.revenue.earningsHint')}</span>
        </div>
      </div>

      <dl className={styles.memos}>
        <div className={styles.memo}>
          <dt>{t('admin.analytics.revenue.refusal')}</dt>
          <dd><PriceLabel piasters={revenue.refusalCommissionPiasters} /></dd>
        </div>
        <div className={styles.memo}>
          <dt>{t('admin.analytics.revenue.ownRider')}</dt>
          <dd><PriceLabel piasters={revenue.ownRiderFeesUnrecordedPiasters} /></dd>
        </div>
        <div className={styles.memo}>
          <dt>{t('admin.analytics.revenue.held')}</dt>
          <dd>{formatCount(revenue.held, locale)}</dd>
        </div>
      </dl>

      <p className={styles.note}>{t('admin.analytics.revenue.noteRefusal')}</p>
      <p className={styles.note}>{t('admin.analytics.revenue.noteOwnRider')}</p>
      <p className={styles.note}>{t('admin.analytics.revenue.noteHeld')}</p>

      <h3 className={styles.subTitle}>{t('admin.analytics.revenue.byDayTitle')}</h3>
      <div className={styles.tableWrap}>
        <table className={styles.table}>
          <thead>
            <tr>
              <th scope="col">{t('admin.analytics.revenue.colDay')}</th>
              <th scope="col">{t('admin.analytics.revenue.commission')}</th>
              <th scope="col">{t('admin.analytics.revenue.promo')}</th>
              <th scope="col">{t('admin.analytics.revenue.net')}</th>
            </tr>
          </thead>
          <tbody>
            {revenue.byDay.map((day) => (
              <tr key={day.day}>
                <th scope="row">{formatDate(day.day, locale)}</th>
                <td><PriceLabel piasters={day.commissionPiasters} /></td>
                <td><PriceLabel piasters={day.promoCostPiasters} /></td>
                <td><PriceLabel piasters={day.netPiasters} /></td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </section>
  );
}
