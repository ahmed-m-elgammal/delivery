'use client';

import { EmptyState } from '@/components/ui/EmptyState';
import { StatRow, StatTile } from '@/components/ui/StatTile';
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeaderCell,
  TableRow,
  TableRowHeader,
} from '@/components/ui/Table';
import { InsightCard, InsightDetails } from '@/components/insight/Insight';
import layout from '@/components/ui/layout.module.css';
import { useI18n } from '@/i18n';
import { formatCount, formatDecimal, formatPlural } from '@/lib/format';
import { mostRejecting, overallRejectRate } from '../../domain/ops-insight';
import type { VendorQuality } from '../../domain/ops';
import { qualityLead } from '../../domain/counts-copy';
import { minutesText, percentText } from '../cell-text';
import styles from './ops.module.css';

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
      ? t('admin.opsplain.quality.mostRejects', {
          name: nameOf(rejecting[0]),
          value: percentText(rejecting[0].rejectRate, t, locale),
        })
      : t('admin.opsplain.quality.noRejects'),
    slowAccept[0]
      ? t('admin.opsplain.quality.slowAccept', {
          name: nameOf(slowAccept[0]),
          value: minutesText(slowAccept[0].acceptMedMin, t, locale),
        })
      : null,
  ].filter((part): part is string => part !== null);

  return (
    <InsightCard title={title} meta={meta}>
      <p className={layout.sectionNote}>
        {qualityLead(t, locale, parts, rejected, percentText(rate, t, locale))} {names.join(' ')}
      </p>

      <StatRow columns={3}>
        <StatTile
          label={t('admin.opsplain.quality.taken')}
          value={formatCount(parts, locale)}
          tone="lead"
        />
        <StatTile
          label={t('admin.ops.quality.colRejected')}
          value={formatCount(rejected, locale)}
          hint={percentText(rate, t, locale)}
          tone={rejected > 0 ? 'alert' : 'default'}
        />
        <StatTile
          label={t('admin.ops.quality.colCancelledByAdmin')}
          value={formatCount(byAdmin, locale)}
        />
      </StatRow>

      <Table plain label={title}>
        <TableHead>
          <TableRow>
            <TableHeaderCell>{t('admin.ops.quality.colVendor')}</TableHeaderCell>
            <TableHeaderCell numeric>{t('admin.ops.quality.colParts')}</TableHeaderCell>
            <TableHeaderCell numeric>{t('admin.ops.quality.colRejected')}</TableHeaderCell>
            <TableHeaderCell numeric>{t('admin.ops.quality.colRejectRate')}</TableHeaderCell>
            <TableHeaderCell numeric>{t('admin.ops.quality.colAcceptMed')}</TableHeaderCell>
            <TableHeaderCell numeric>{t('admin.ops.quality.colAcceptP90')}</TableHeaderCell>
            <TableHeaderCell numeric>{t('admin.ops.quality.colOverAlert')}</TableHeaderCell>
            <TableHeaderCell numeric>{t('admin.ops.quality.colCancelledByAdmin')}</TableHeaderCell>
            <TableHeaderCell numeric>{t('admin.ops.quality.colSoldOut')}</TableHeaderCell>
          </TableRow>
        </TableHead>
        <TableBody>
          {quality.vendors.map((vendor) => (
            <TableRow key={vendor.vendorId}>
              <TableRowHeader>{nameOf(vendor)}</TableRowHeader>
              <TableCell numeric>{formatCount(vendor.parts, locale)}</TableCell>
              <TableCell numeric>{formatCount(vendor.rejected, locale)}</TableCell>
              <TableCell numeric>{percentText(vendor.rejectRate, t, locale)}</TableCell>
              <TableCell numeric>{minutesText(vendor.acceptMedMin, t, locale)}</TableCell>
              <TableCell numeric>{minutesText(vendor.acceptP90Min, t, locale)}</TableCell>
              <TableCell numeric>{percentText(vendor.overAlertShare, t, locale)}</TableCell>
              <TableCell numeric>{formatCount(vendor.cancelledByAdmin, locale)}</TableCell>
              <TableCell numeric>
                {vendor.soldOutLines === null ? (
                  <span className={styles.needsData} title={t('admin.ops.quality.soldOutWhy')}>
                    {t('admin.ops.needsData')}
                  </span>
                ) : (
                  formatCount(vendor.soldOutLines, locale)
                )}
              </TableCell>
            </TableRow>
          ))}
        </TableBody>
      </Table>

      <InsightDetails>
        <p className={layout.sectionNote}>
          {t('admin.ops.quality.note', { alert: minutesText(quality.vendorAlertMin, t, locale) })}
        </p>
        {quality.held > 0 ? (
          <p className={layout.sectionNote}>
            {formatPlural(quality.held, locale, t, {
              one: 'admin.ops.quality.held.one',
              two: 'admin.ops.quality.held.two',
              few: 'admin.ops.quality.held.few',
              many: 'admin.ops.quality.held.many',
            })}
          </p>
        ) : null}
        <p className={layout.sectionNote}>{t('admin.ops.quality.soldOutWhy')}</p>
      </InsightDetails>
    </InsightCard>
  );
}
