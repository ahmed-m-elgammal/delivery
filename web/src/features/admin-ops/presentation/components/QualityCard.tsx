'use client';

import { BarList } from '@/components/charts/BarList';
import { EmptyState } from '@/components/ui/EmptyState';
import { InsightCard, InsightCharts, InsightDetails, InsightLead, InsightTile, InsightTiles } from '@/components/insight/Insight';
import { useI18n } from '@/i18n';
import { formatCount, formatDecimal, formatPlural } from '@/lib/format';
import { mostRejecting, overallRejectRate } from '../../domain/ops-insight';
import type { VendorQuality } from '../../domain/ops';
import { minutesText, percentText } from '../cell-text';
import styles from './ops.module.css';

const TOP = 8;

/** Q9: how often a vendor rejects, how fast it accepts, and what needs data. */
export function QualityCard({ quality }: { quality: VendorQuality }) {
  const { t, locale } = useI18n();
  const title = t('admin.ops.quality.title');
  const meta = t(`admin.ops.period.${quality.period}`);
  const nameOf = (row: { nameAr: string; nameEn: string }) => (locale === 'ar' ? row.nameAr : row.nameEn);

  if (quality.vendors.length === 0) {
    return (
      <InsightCard title={title} meta={meta}>
        <EmptyState title={t('admin.ops.quality.empty')} hint={t('admin.ops.quality.emptyHint')} />
      </InsightCard>
    );
  }

  const parts = quality.vendors.reduce((sum, row) => sum + row.parts, 0);
  const rejected = quality.vendors.reduce((sum, row) => sum + row.rejected, 0);
  const byAdmin = quality.vendors.reduce((sum, row) => sum + row.cancelledByAdmin, 0);
  const rate = overallRejectRate(quality);
  const rejecting = mostRejecting(quality.vendors);
  const slowAccept = [...quality.vendors]
    .filter((row) => row.acceptMedMin !== null)
    .sort((a, b) => (b.acceptMedMin ?? 0) - (a.acceptMedMin ?? 0));
  const names = [
    rejecting[0]
      ? t('admin.opsplain.quality.mostRejects', { name: nameOf(rejecting[0]), value: percentText(rejecting[0].rejectRate, t, locale) })
      : t('admin.opsplain.quality.noRejects'),
    slowAccept[0]
      ? t('admin.opsplain.quality.slowAccept', { name: nameOf(slowAccept[0]), value: minutesText(slowAccept[0].acceptMedMin, t, locale) })
      : null,
  ].filter((part): part is string => part !== null);
  const percentValue = (value: number) => t('admin.ops.percent', { value: formatDecimal(value, locale) });
  const minuteValue = (value: number) => t('admin.ops.minutes', { value: formatDecimal(value, locale) });

  return (
    <InsightCard title={title} meta={meta}>
      <InsightLead
        lead={t('admin.opsplain.quality.lead', {
          parts: formatCount(parts, locale),
          rejected: formatCount(rejected, locale),
          rate: percentText(rate, t, locale),
        })}
        names={names.join(' ')}
        means={t('admin.opsplain.quality.means')}
      />
      <InsightTiles>
        <InsightTile label={t('admin.opsplain.quality.taken')} value={formatCount(parts, locale)} />
        <InsightTile label={t('admin.ops.quality.colRejected')} value={formatCount(rejected, locale)} hint={percentText(rate, t, locale)} />
        <InsightTile label={t('admin.ops.quality.colCancelledByAdmin')} value={formatCount(byAdmin, locale)} />
      </InsightTiles>
      <InsightCharts>
        <div>
          <h3 className={styles.subTitle}>{t('admin.opsplain.quality.rateBars')}</h3>
          <BarList
            items={rejecting.slice(0, TOP).map((row) => ({ id: row.vendorId, label: nameOf(row), value: row.rejectRate ?? 0 }))}
            formatValue={percentValue}
            emptyLabel={t('admin.opsplain.quality.noRejects')}
          />
        </div>
        <div>
          <h3 className={styles.subTitle}>{t('admin.opsplain.quality.acceptBars')}</h3>
          <BarList
            items={slowAccept.slice(0, TOP).map((row) => ({ id: row.vendorId, label: nameOf(row), value: row.acceptMedMin ?? 0 }))}
            formatValue={minuteValue}
            emptyLabel={t('admin.ops.noValue')}
          />
        </div>
      </InsightCharts>

      <InsightDetails>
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
        <p className={styles.note}>{t('admin.ops.quality.soldOutWhy')}</p>
      </InsightDetails>
    </InsightCard>
  );
}
