'use client';

import { EmptyState } from '@/components/ui/EmptyState';
import { PriceLabel } from '@/components/ui/PriceLabel';
import { useI18n } from '@/i18n';
import { formatClock, formatCount } from '@/lib/format';
import { cashIsEmpty, type CashPosition } from '../../domain/analytics';
import styles from './analytics.module.css';

/** Q1, Q3 and Q15: where the cash is, and how much of it has sat too long. */
export function CashCard({ cash }: { cash: CashPosition }) {
  const { t, locale } = useI18n();
  const ageText = (hours: number | null) =>
    hours === null ? t('admin.analytics.cash.noAge') : t('admin.analytics.cash.age', { hours: formatCount(hours, locale) });

  return (
    <section className={styles.card}>
      <header className={styles.cardHead}>
        <h2 className={styles.cardTitle}>{t('admin.analytics.cash.title')}</h2>
        <span className={styles.cardMeta}>{t('admin.analytics.cash.asOf', { time: formatClock(cash.asOf, locale) })}</span>
      </header>

      <div className={styles.risk}>
        <span className={styles.riskLabel}>{t('admin.analytics.cash.atRisk')}</span>
        <span className={styles.riskValue}>
          <PriceLabel piasters={cash.atRisk.totalPiasters} />
        </span>
        <span className={styles.riskHint}>
          {t('admin.analytics.cash.atRiskHint', { hours: formatCount(cash.atRisk.ageHours, locale) })}
        </span>
        <span className={styles.riskParts}>
          <span>
            {t('admin.analytics.cash.atRiskRiders')} <PriceLabel piasters={cash.atRisk.riderCashPiasters} />
          </span>
          <span>
            {t('admin.analytics.cash.atRiskCustomers')} <PriceLabel piasters={cash.atRisk.customerDebtPiasters} />
          </span>
        </span>
      </div>

      <div className={styles.tiles}>
        <div className={styles.tile}>
          <span className={styles.tileLabel}>{t('admin.analytics.cash.riderCash')}</span>
          <span className={styles.tileValue}><PriceLabel piasters={cash.totals.riderCashPiasters} /></span>
          <span className={styles.tileHint}>{t('admin.analytics.cash.riderCashHint')}</span>
        </div>
        <div className={styles.tile}>
          <span className={styles.tileLabel}>{t('admin.analytics.cash.vendorOwed')}</span>
          <span className={styles.tileValue}><PriceLabel piasters={cash.totals.vendorOwedPiasters} /></span>
          <span className={styles.tileHint}>{t('admin.analytics.cash.vendorOwedHint')}</span>
        </div>
        <div className={styles.tile}>
          <span className={styles.tileLabel}>{t('admin.analytics.cash.customerDebt')}</span>
          <span className={styles.tileValue}><PriceLabel piasters={cash.totals.customerDebtPiasters} /></span>
          <span className={styles.tileHint}>
            {t('admin.analytics.cash.customerDebtHint', { count: formatCount(cash.customers.count, locale) })}
          </span>
        </div>
      </div>

      {cashIsEmpty(cash) ? (
        <EmptyState title={t('admin.analytics.cash.empty')} hint={t('admin.analytics.cash.emptyHint')} />
      ) : (
        <>
          <h3 className={styles.subTitle}>{t('admin.analytics.cash.ridersTitle')}</h3>
          {cash.riders.length === 0 ? (
            <p className={styles.hint}>{t('admin.analytics.cash.noRiders')}</p>
          ) : (
            <div className={styles.tableWrap}>
              <table className={styles.table}>
                <thead>
                  <tr>
                    <th scope="col">{t('admin.analytics.cash.colRider')}</th>
                    <th scope="col">{t('admin.analytics.cash.colPhone')}</th>
                    <th scope="col">{t('admin.analytics.cash.colBalance')}</th>
                    <th scope="col">{t('admin.analytics.cash.colAge')}</th>
                    <th scope="col">{t('admin.analytics.cash.colOpenParts')}</th>
                  </tr>
                </thead>
                <tbody>
                  {cash.riders.map((rider) => (
                    <tr key={rider.riderId}>
                      <th scope="row">{rider.name}</th>
                      <td dir="ltr">{rider.phone ?? t('admin.analytics.cash.noPhone')}</td>
                      <td><PriceLabel piasters={rider.balancePiasters} /></td>
                      <td>{ageText(rider.ageHours)}</td>
                      <td>{formatCount(rider.openParts, locale)}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}

          <h3 className={styles.subTitle}>{t('admin.analytics.cash.vendorsTitle')}</h3>
          {cash.vendors.length === 0 ? (
            <p className={styles.hint}>{t('admin.analytics.cash.noVendors')}</p>
          ) : (
            <div className={styles.tableWrap}>
              <table className={styles.table}>
                <thead>
                  <tr>
                    <th scope="col">{t('admin.analytics.cash.colVendor')}</th>
                    <th scope="col">{t('admin.analytics.cash.colBalance')}</th>
                    <th scope="col">{t('admin.analytics.cash.colAge')}</th>
                  </tr>
                </thead>
                <tbody>
                  {cash.vendors.map((vendor) => (
                    <tr key={vendor.vendorId}>
                      <th scope="row">{locale === 'ar' ? vendor.nameAr : vendor.nameEn}</th>
                      <td><PriceLabel piasters={vendor.balancePiasters} /></td>
                      <td>{ageText(vendor.ageHours)}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
        </>
      )}

      <p className={styles.note}>{t('admin.analytics.cash.note')}</p>
    </section>
  );
}
