'use client';

import { BarList, type BarItem } from '@/components/charts/BarList';
import { EmptyState } from '@/components/ui/EmptyState';
import { useI18n } from '@/i18n';
import { promoIsEmpty, type PromoEffect } from '../../domain/growth';
import { DeltaBadge } from '@/components/charts/DeltaBadge';
import { percentChange } from '../../domain/previous-compare';
import { moneyText, rateText, countText, plainFormat, percentFormat } from '../cell-text';
import { promoLead, promoNamed } from '../plain-text';
import { KpiTile } from './KpiTile';
import { SectionLead } from './SectionLead';
import styles from './growth.module.css';

/** Q4: what platform promos cost, and whether the customers came back. */
export function PromoEffectCard({ promo }: { promo: PromoEffect }) {
  const { t, locale } = useI18n();
  const fmt = plainFormat(t, locale);
  const percent = percentFormat(t, locale);
  const before = promo.previous;

  if (promoIsEmpty(promo)) {
    return (
      <section className={styles.card}>
        <header className={styles.cardHead}>
          <h2 className={styles.cardTitle}>{t('admin.growth.promo.title')}</h2>
        </header>
        <EmptyState title={t('admin.growth.promo.empty')} hint={t('admin.growth.promo.emptyHint')} />
      </section>
    );
  }

  const costBars: BarItem[] = promo.promos.map((row) => ({
    id: row.promoId,
    label: row.code,
    value: row.costPiasters,
    note: t('admin.growth.promo.uses', { count: fmt.countNoun(row.uses, 'use') }),
  }));
  const rateBars: BarItem[] = promo.promos.map((row) => ({
    id: row.promoId,
    label: row.code,
    value: row.repeatRate ?? 0,
    note: t('admin.growth.promo.uses', { count: fmt.countNoun(row.uses, 'use') }),
  }));

  return (
    <section className={styles.card}>
      <header className={styles.cardHead}>
        <h2 className={styles.cardTitle}>{t('admin.growth.promo.title')}</h2>
        <span className={styles.cardMeta}>
          {t('admin.growth.promo.window', { days: fmt.countNoun(promo.windowDays, 'day') })}
        </span>
      </header>

      <SectionLead
        lead={promoLead(promo, fmt)}
        names={promoNamed(promo, fmt)}
        means={t('admin.plain.promo.means')}
      />

      <div className={styles.tiles}>
        <KpiTile
          label={t('admin.growth.promo.cost')}
          value={moneyText(promo.total.costPiasters, t, locale)}
          hint={t('admin.growth.promo.uses', { count: fmt.countNoun(promo.total.uses, 'use') })}
          delta={
            <DeltaBadge
              change={percentChange(promo.total.costPiasters, before?.total.costPiasters ?? null)}
              goodWhen="down"
              formatChange={percent}
            />
          }
        />
        <KpiTile
          label={t('admin.growth.promo.repeatRate')}
          value={rateText(promo.total.repeatRate, t, locale)}
          hint={t('admin.growth.promo.baseline', {
            value: rateText(promo.total.baselineRepeatRate, t, locale),
          })}
          delta={
            <DeltaBadge
              change={percentChange(promo.total.repeatRate, before?.total.repeatRate ?? null)}
              goodWhen="up"
              formatChange={percent}
            />
          }
        />
        <KpiTile
          label={t('admin.growth.promo.customers')}
          value={countText(promo.total.customers, locale)}
          hint={t('admin.growth.promo.openWindow', {
            count: fmt.countNoun(promo.total.openWindowCustomers, 'customer'),
          })}
          delta={
            <DeltaBadge
              change={percentChange(promo.total.customers, before?.total.customers ?? null)}
              goodWhen="up"
              formatChange={percent}
            />
          }
        />
      </div>

      <div className={styles.chartGrid}>
        <div>
          <h3 className={styles.subTitle}>{t('admin.growth.visual.promoCost')}</h3>
          <BarList
            items={costBars}
            formatValue={(value) => moneyText(value, t, locale)}
            emptyLabel={t('admin.growth.visual.rankEmpty')}
          />
        </div>
        <div>
          <h3 className={styles.subTitle}>{t('admin.growth.visual.promoRepeat')}</h3>
          <BarList
            items={rateBars}
            formatValue={(value) => rateText(value, t, locale)}
            emptyLabel={t('admin.growth.visual.rankEmpty')}
          />
        </div>
      </div>

      <details className={styles.details}>
        <summary className={styles.detailsSummary}>{t('admin.charts.details')}</summary>
        <div className={styles.tableWrap}>
          <table className={styles.table}>
            <thead>
              <tr>
                <th scope="col">{t('admin.growth.promo.colCode')}</th>
                <th scope="col">{t('admin.growth.promo.colUses')}</th>
                <th scope="col">{t('admin.growth.promo.colCost')}</th>
                <th scope="col">{t('admin.growth.promo.colCustomers')}</th>
                <th scope="col">{t('admin.growth.promo.colOrdersAfter')}</th>
                <th scope="col">{t('admin.growth.promo.colRepeatRate')}</th>
                <th scope="col">{t('admin.growth.promo.colBaseline')}</th>
              </tr>
            </thead>
            <tbody>
              {promo.promos.map((row) => (
                <tr key={row.promoId}>
                  <th scope="row">{row.code}</th>
                  <td>{countText(row.uses, locale)}</td>
                  <td>{moneyText(row.costPiasters, t, locale)}</td>
                  <td>{countText(row.customers, locale)}</td>
                  <td>{countText(row.ordersAfter, locale)}</td>
                  <td>{rateText(row.repeatRate, t, locale)}</td>
                  <td>{rateText(row.baselineRepeatRate, t, locale)}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
        <p className={styles.note}>{t('admin.growth.promo.note')}</p>
      </details>
    </section>
  );
}
