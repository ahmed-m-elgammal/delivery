'use client';

import { EmptyState } from '@/components/ui/EmptyState';
import { useI18n } from '@/i18n';
import { formatCount, formatPlural } from '@/lib/format';
import type { VendorQuality } from '../../domain/ops';
import { minutesText, percentText } from '../cell-text';
import styles from './ops.module.css';

/** Q9: how often a vendor rejects, how fast it accepts, and what needs data. */
export function QualityCard({ quality }: { quality: VendorQuality }) {
  const { t, locale } = useI18n();

  return (
    <section className={styles.card}>
      <header className={styles.cardHead}>
        <h2 className={styles.cardTitle}>{t('admin.ops.quality.title')}</h2>
        <span className={styles.cardMeta}>{t(`admin.ops.period.${quality.period}`)}</span>
      </header>

      <p className={styles.note}>
        {t('admin.ops.quality.note', { alert: minutesText(quality.vendorAlertMin, t, locale) })}
      </p>
      {quality.held > 0 ? (
        <p className={styles.note}>
          {formatPlural(quality.held, locale, t, {
            one: 'admin.ops.quality.held.one',
            two: 'admin.ops.quality.held.two',
            few: 'admin.ops.quality.held.few',
            many: 'admin.ops.quality.held.many',
          })}
        </p>
      ) : null}

      {quality.vendors.length === 0 ? (
        <EmptyState title={t('admin.ops.quality.empty')} hint={t('admin.ops.quality.emptyHint')} />
      ) : (
        <div className={styles.tableWrap}>
          <table className={styles.table}>
            <thead>
              <tr>
                <th scope="col">{t('admin.ops.quality.colVendor')}</th>
                <th scope="col">{t('admin.ops.quality.colParts')}</th>
                <th scope="col">{t('admin.ops.quality.colRejected')}</th>
                <th scope="col">{t('admin.ops.quality.colRejectRate')}</th>
                <th scope="col">{t('admin.ops.quality.colCancelledByAdmin')}</th>
                <th scope="col">{t('admin.ops.quality.colAcceptMed')}</th>
                <th scope="col">{t('admin.ops.quality.colAcceptP90')}</th>
                <th scope="col">{t('admin.ops.quality.colOverAlert')}</th>
                <th scope="col">{t('admin.ops.quality.colSoldOut')}</th>
              </tr>
            </thead>
            <tbody>
              {quality.vendors.map((vendor) => (
                <tr key={vendor.vendorId}>
                  <th scope="row">{locale === 'ar' ? vendor.nameAr : vendor.nameEn}</th>
                  <td>{formatCount(vendor.parts, locale)}</td>
                  <td>{formatCount(vendor.rejected, locale)}</td>
                  <td>{percentText(vendor.rejectRate, t, locale)}</td>
                  <td>{formatCount(vendor.cancelledByAdmin, locale)}</td>
                  <td>{minutesText(vendor.acceptMedMin, t, locale)}</td>
                  <td>{minutesText(vendor.acceptP90Min, t, locale)}</td>
                  <td>{percentText(vendor.overAlertShare, t, locale)}</td>
                  <td>
                    {vendor.soldOutLines === null ? (
                      <span className={styles.needsData} title={t('admin.ops.quality.soldOutWhy')}>
                        {t('admin.ops.needsData')}
                      </span>
                    ) : (
                      formatCount(vendor.soldOutLines, locale)
                    )}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
      <p className={styles.note}>{t('admin.ops.quality.soldOutWhy')}</p>
    </section>
  );
}
