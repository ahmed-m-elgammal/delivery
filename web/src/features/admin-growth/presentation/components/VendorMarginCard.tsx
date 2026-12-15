'use client';

import { BarList, type BarItem } from '@/components/charts/BarList';
import { DeltaBadge } from '@/components/charts/DeltaBadge';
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
import { marginIsEmpty, type VendorMargin } from '../../domain/growth';
import { percentChange } from '../../domain/previous-compare';
import { moneyText, plainFormat, percentFormat, rateText } from '../cell-text';
import { marginLead, marginNamed } from '../plain-text';

/** Q5 and Q14: what each vendor sells, what the platform keeps, how concentrated it is. */
export function VendorMarginCard({ margin }: { margin: VendorMargin }) {
  const { t, locale } = useI18n();
  const fmt = plainFormat(t, locale);
  const percent = percentFormat(t, locale);
  const title = t('admin.growth.margin.title');
  const nameOf = (row: VendorMargin['vendors'][number]) => (locale === 'ar' ? row.nameAr : row.nameEn);

  const sumOf = (
    rows: VendorMargin['vendors'],
    pick: (row: VendorMargin['vendors'][number]) => number,
  ) => rows.reduce((sum, row) => sum + pick(row), 0);
  const sales = sumOf(margin.vendors, (row) => row.gmvPiasters);
  const kept = sumOf(margin.vendors, (row) => row.platformMarginPiasters);
  const previousSales = margin.previous ? sumOf(margin.previous.vendors, (row) => row.gmvPiasters) : null;
  const previousKept = margin.previous
    ? sumOf(margin.previous.vendors, (row) => row.platformMarginPiasters)
    : null;

  if (marginIsEmpty(margin)) {
    return (
      <InsightCard title={title}>
        <EmptyState title={t('admin.growth.margin.empty')} hint={t('admin.growth.margin.emptyHint')} />
      </InsightCard>
    );
  }

  const lead = marginLead(margin, fmt);
  const named = marginNamed(margin, nameOf, fmt);
  const ranked: BarItem[] = [...margin.vendors]
    .sort((a, b) => b.gmvPiasters - a.gmvPiasters)
    .slice(0, 8)
    .map((row) => ({
      id: row.vendorId,
      label: nameOf(row),
      value: row.gmvPiasters,
      note: t('admin.growth.visual.marginNote', {
        value: moneyText(row.platformMarginPiasters, t, locale),
      }),
    }));

  return (
    <InsightCard
      title={title}
      meta={t('admin.growth.margin.count', {
        count: fmt.countNoun(margin.vendors.length, 'vendor'),
      })}
    >
      <p className={layout.sectionNote}>
        {t(lead.key, lead.vars)}
        {named ? ` ${t(named.key, named.vars)}` : ''}
      </p>

      <StatRow columns={3}>
        <StatTile
          label={t('admin.growth.margin.sales')}
          value={moneyText(sales, t, locale)}
          hint={t('admin.growth.margin.top3GmvHint', { value: rateText(margin.top3.gmvShare, t, locale) })}
          tone="lead"
          foot={<DeltaBadge change={percentChange(sales, previousSales)} goodWhen="up" formatChange={percent} />}
        />
        <StatTile
          label={t('admin.growth.margin.keep')}
          value={moneyText(kept, t, locale)}
          hint={t('admin.growth.margin.rest', {
            value: rateText(margin.top3.restRevenueShare, t, locale),
          })}
          foot={<DeltaBadge change={percentChange(kept, previousKept)} goodWhen="up" formatChange={percent} />}
        />
        <StatTile
          label={t('admin.growth.margin.top3Gmv')}
          value={rateText(margin.top3.gmvShare, t, locale)}
          hint={t('admin.growth.margin.rest', { value: rateText(margin.top3.restGmvShare, t, locale) })}
        />
      </StatRow>

      <h3 className={layout.eyebrow}>{t('admin.growth.visual.vendorRank')}</h3>
      <BarList
        items={ranked}
        formatValue={(value) => moneyText(value, t, locale)}
        emptyLabel={t('admin.growth.visual.rankEmpty')}
      />

      <InsightDetails>
        <Table plain label={title}>
          <TableHead>
            <TableRow>
              <TableHeaderCell>{t('admin.growth.margin.colVendor')}</TableHeaderCell>
              <TableHeaderCell numeric>{t('admin.growth.margin.colGmv')}</TableHeaderCell>
              <TableHeaderCell numeric>{t('admin.growth.margin.colPayable')}</TableHeaderCell>
              <TableHeaderCell numeric>{t('admin.growth.margin.colCommission')}</TableHeaderCell>
              <TableHeaderCell numeric>{t('admin.growth.margin.colPromo')}</TableHeaderCell>
              <TableHeaderCell numeric>{t('admin.growth.margin.colMargin')}</TableHeaderCell>
              <TableHeaderCell numeric>{t('admin.growth.margin.colRefusalPaid')}</TableHeaderCell>
            </TableRow>
          </TableHead>
          <TableBody>
            {margin.vendors.map((row) => (
              <TableRow key={row.vendorId}>
                <TableRowHeader>{nameOf(row)}</TableRowHeader>
                <TableCell numeric>{moneyText(row.gmvPiasters, t, locale)}</TableCell>
                <TableCell numeric>{moneyText(row.payablePiasters, t, locale)}</TableCell>
                <TableCell numeric>{moneyText(row.commissionAllocatedPiasters, t, locale)}</TableCell>
                <TableCell numeric>{moneyText(row.promoDiscountPiasters, t, locale)}</TableCell>
                <TableCell numeric>{moneyText(row.platformMarginPiasters, t, locale)}</TableCell>
                <TableCell numeric>{moneyText(row.refusalFoodPaidPiasters, t, locale)}</TableCell>
              </TableRow>
            ))}
          </TableBody>
        </Table>
        <p className={layout.sectionNote}>{t('admin.growth.margin.note')}</p>
      </InsightDetails>
    </InsightCard>
  );
}
