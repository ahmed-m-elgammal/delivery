'use client';

import { BarList, type BarItem } from '@/components/charts/BarList';
import { EmptyState } from '@/components/ui/EmptyState';
import { useI18n } from '@/i18n';
import { marginIsEmpty, type VendorMargin } from '../../domain/growth';
import { DeltaBadge } from '@/components/charts/DeltaBadge';
import { percentChange } from '../../domain/previous-compare';
import { moneyText, rateText, countText, plainFormat, percentFormat } from '../cell-text';
import { marginLead, marginNamed } from '../plain-text';
import { KpiTile } from './KpiTile';
import { SectionLead } from './SectionLead';
import styles from './growth.module.css';

/** Q5 and Q14: what each vendor sells, what the platform keeps, how concentrated it is. */
export function VendorMarginCard({ margin }: { margin: VendorMargin }) {
  const { t, locale } = useI18n();
  const fmt = plainFormat(t, locale);
  const percent = percentFormat(t, locale);
  const nameOf = (row: (typeof margin.vendors)[number]) => (locale === 'ar' ? row.nameAr : row.nameEn);

  const sumOf = (rows: VendorMargin['vendors'], pick: (row: VendorMargin['vendors'][number]) => number) =>
    rows.reduce((sum, row) => sum + pick(row), 0);
  const sales = sumOf(margin.vendors, (row) => row.gmvPiasters);
  const kept = sumOf(margin.vendors, (row) => row.platformMarginPiasters);
  const previousSales = margin.previous ? sumOf(margin.previous.vendors, (row) => row.gmvPiasters) : null;
  const previousKept = margin.previous ? sumOf(margin.previous.vendors, (row) => row.platformMarginPiasters) : null;

  if (marginIsEmpty(margin)) {
    return (
      <section className={styles.card}>
        <header className={styles.cardHead}>
          <h2 className={styles.cardTitle}>{t('admin.growth.margin.title')}</h2>
        </header>
        <EmptyState title={t('admin.growth.margin.empty')} hint={t('admin.growth.margin.emptyHint')} />
      </section>
    );
  }

  const ranked: BarItem[] = [...margin.vendors]
    .sort((a, b) => b.gmvPiasters - a.gmvPiasters)
    .slice(0, 8)
    .map((row) => ({
      id: row.vendorId,
      label: locale === 'ar' ? row.nameAr : row.nameEn,
      value: row.gmvPiasters,
      note: t('admin.growth.visual.marginNote', {
        value: moneyText(row.platformMarginPiasters, t, locale),
      }),
    }));

  return (
    <section className={styles.card}>
      <header className={styles.cardHead}>
        <h2 className={styles.cardTitle}>{t('admin.growth.margin.title')}</h2>
        <span className={styles.cardMeta}>
          {t('admin.growth.margin.count', { count: fmt.countNoun(margin.vendors.length, 'vendor') })}
        </span>
      </header>

      <SectionLead
        lead={marginLead(margin, fmt)}
        names={marginNamed(margin, nameOf, fmt)}
        means={t('admin.plain.margin.means')}
      />

      <div className={styles.tiles}>
        <KpiTile
          label={t('admin.growth.margin.sales')}
          value={moneyText(sales, t, locale)}
          hint={t('admin.growth.margin.top3GmvHint', { value: rateText(margin.top3.gmvShare, t, locale) })}
          delta={<DeltaBadge change={percentChange(sales, previousSales)} goodWhen="up" formatChange={percent} />}
        />
        <KpiTile
          label={t('admin.growth.margin.keep')}
          value={moneyText(kept, t, locale)}
          hint={t('admin.growth.margin.rest', { value: rateText(margin.top3.restRevenueShare, t, locale) })}
          delta={<DeltaBadge change={percentChange(kept, previousKept)} goodWhen="up" formatChange={percent} />}
        />
        <KpiTile
          label={t('admin.growth.margin.top3Gmv')}
          value={rateText(margin.top3.gmvShare, t, locale)}
          hint={t('admin.growth.margin.rest', { value: rateText(margin.top3.restGmvShare, t, locale) })}
        />
      </div>

      <h3 className={styles.subTitle}>{t('admin.growth.visual.vendorRank')}</h3>
      <BarList
        items={ranked}
        formatValue={(value) => moneyText(value, t, locale)}
        emptyLabel={t('admin.growth.visual.rankEmpty')}
      />

      <details className={styles.details}>
        <summary className={styles.detailsSummary}>{t('admin.charts.details')}</summary>
        <div className={styles.tableWrap}>
          <table className={styles.table}>
            <thead>
              <tr>
                <th scope="col">{t('admin.growth.margin.colVendor')}</th>
                <th scope="col">{t('admin.growth.margin.colGmv')}</th>
                <th scope="col">{t('admin.growth.margin.colPayable')}</th>
                <th scope="col">{t('admin.growth.margin.colCommission')}</th>
                <th scope="col">{t('admin.growth.margin.colPromo')}</th>
                <th scope="col">{t('admin.growth.margin.colMargin')}</th>
                <th scope="col">{t('admin.growth.margin.colRefusalPaid')}</th>
              </tr>
            </thead>
            <tbody>
              {margin.vendors.map((row) => (
                <tr key={row.vendorId}>
                  <th scope="row">{locale === 'ar' ? row.nameAr : row.nameEn}</th>
                  <td>{moneyText(row.gmvPiasters, t, locale)}</td>
                  <td>{moneyText(row.payablePiasters, t, locale)}</td>
                  <td>{moneyText(row.commissionAllocatedPiasters, t, locale)}</td>
                  <td>{moneyText(row.promoDiscountPiasters, t, locale)}</td>
                  <td>{moneyText(row.platformMarginPiasters, t, locale)}</td>
                  <td>{moneyText(row.refusalFoodPaidPiasters, t, locale)}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
        <p className={styles.note}>{t('admin.growth.margin.note')}</p>
      </details>
    </section>
  );
}
