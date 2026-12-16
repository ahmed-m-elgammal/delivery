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
import { promoIsEmpty, type PromoEffect } from '../../domain/growth';
import { percentChange } from '../../domain/previous-compare';
import { countText, moneyText, plainFormat, percentFormat, rateText } from '../cell-text';
import { promoLead, promoNamed } from '../plain-text';

/** Q4: what platform promos cost, and whether the customers came back. */
export function PromoEffectCard({ promo }: { promo: PromoEffect }) {
  const { t, locale } = useI18n();
  const fmt = plainFormat(t, locale);
  const percent = percentFormat(t, locale);
  const before = promo.previous;
  const title = t('admin.growth.promo.title');

  if (promoIsEmpty(promo)) {
    return (
      <InsightCard title={title}>
        <EmptyState title={t('admin.growth.promo.empty')} hint={t('admin.growth.promo.emptyHint')} />
      </InsightCard>
    );
  }

  const lead = promoLead(promo, fmt);
  const named = promoNamed(promo, fmt);
  const costBars: BarItem[] = promo.promos.map((row) => ({
    id: row.promoId,
    label: row.code,
    value: row.costPiasters,
    note: t('admin.growth.promo.uses', { count: fmt.countNoun(row.uses, 'use') }),
  }));

  return (
    <InsightCard
      title={title}
      meta={t('admin.growth.promo.window', { days: fmt.countNoun(promo.windowDays, 'day') })}
    >
      <p className={layout.sectionNote}>
        {t(lead.key, lead.vars)}
        {named ? ` ${t(named.key, named.vars)}` : ''}
      </p>

      <StatRow columns={3}>
        <StatTile
          label={t('admin.growth.promo.cost')}
          value={moneyText(promo.total.costPiasters, t, locale)}
          hint={t('admin.growth.promo.uses', {
            count: fmt.countNoun(promo.total.uses, 'use'),
          })}
          tone="lead"
          foot={
            <DeltaBadge
              change={percentChange(promo.total.costPiasters, before?.total.costPiasters ?? null)}
              goodWhen="down"
              formatChange={percent}
            />
          }
        />
        <StatTile
          label={t('admin.growth.promo.repeatRate')}
          value={rateText(promo.total.repeatRate, t, locale)}
          hint={t('admin.growth.promo.baseline', {
            value: rateText(promo.total.baselineRepeatRate, t, locale),
          })}
          foot={
            <DeltaBadge
              change={percentChange(promo.total.repeatRate, before?.total.repeatRate ?? null)}
              goodWhen="up"
              formatChange={percent}
            />
          }
        />
        <StatTile
          label={t('admin.growth.promo.customers')}
          value={countText(promo.total.customers, locale)}
          hint={t('admin.growth.promo.openWindow', {
            count: fmt.countNoun(promo.total.openWindowCustomers, 'customer'),
          })}
          foot={
            <DeltaBadge
              change={percentChange(promo.total.customers, before?.total.customers ?? null)}
              goodWhen="up"
              formatChange={percent}
            />
          }
        />
      </StatRow>

      <h3 className={layout.eyebrow}>{t('admin.growth.visual.promoCost')}</h3>
      <BarList
        items={costBars}
        formatValue={(value) => moneyText(value, t, locale)}
        emptyLabel={t('admin.growth.visual.rankEmpty')}
      />

      <InsightDetails>
        <Table plain label={title}>
          <TableHead>
            <TableRow>
              <TableHeaderCell>{t('admin.growth.promo.colCode')}</TableHeaderCell>
              <TableHeaderCell numeric>{t('admin.growth.promo.colUses')}</TableHeaderCell>
              <TableHeaderCell numeric>{t('admin.growth.promo.colCost')}</TableHeaderCell>
              <TableHeaderCell numeric>{t('admin.growth.promo.colCustomers')}</TableHeaderCell>
              <TableHeaderCell numeric>{t('admin.growth.promo.colOrdersAfter')}</TableHeaderCell>
              <TableHeaderCell numeric>{t('admin.growth.promo.colRepeatRate')}</TableHeaderCell>
              <TableHeaderCell numeric>{t('admin.growth.promo.colBaseline')}</TableHeaderCell>
            </TableRow>
          </TableHead>
          <TableBody>
            {promo.promos.map((row) => (
              <TableRow key={row.promoId}>
                <TableRowHeader>{row.code}</TableRowHeader>
                <TableCell numeric>{countText(row.uses, locale)}</TableCell>
                <TableCell numeric>{moneyText(row.costPiasters, t, locale)}</TableCell>
                <TableCell numeric>{countText(row.customers, locale)}</TableCell>
                <TableCell numeric>{countText(row.ordersAfter, locale)}</TableCell>
                <TableCell numeric>{rateText(row.repeatRate, t, locale)}</TableCell>
                <TableCell numeric>{rateText(row.baselineRepeatRate, t, locale)}</TableCell>
              </TableRow>
            ))}
          </TableBody>
        </Table>
        <p className={layout.sectionNote}>{t('admin.growth.promo.note')}</p>
      </InsightDetails>
    </InsightCard>
  );
}
