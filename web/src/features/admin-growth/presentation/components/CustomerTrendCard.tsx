'use client';

import { AreaChart, type ChartPoint } from '@/components/charts/AreaChart';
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
import { formatDay } from '@/lib/format';
import { trendIsEmpty, type CustomerTrend } from '../../domain/growth';
import { percentChange } from '../../domain/previous-compare';
import { countText, moneyText, plainFormat, percentFormat, rateText } from '../cell-text';
import { trendLead } from '../plain-text';

/** Q12 and Q13: new and repeat customers, order value, orders per customer. */
export function CustomerTrendCard({ trend }: { trend: CustomerTrend }) {
  const { t, locale } = useI18n();
  const fmt = plainFormat(t, locale);
  const percent = percentFormat(t, locale);
  const before = trend.previous;
  const title = t('admin.growth.trend.title');

  if (trendIsEmpty(trend)) {
    return (
      <InsightCard title={title}>
        <EmptyState title={t('admin.growth.trend.empty')} hint={t('admin.growth.trend.emptyHint')} />
      </InsightCard>
    );
  }

  const { totals, byDay } = trend;
  const lead = trendLead(trend, fmt);
  const chronological = [...byDay].reverse();
  const points: ChartPoint[] = chronological.map((row) => ({
    label: formatDay(row.day, locale),
    value: row.orders,
    secondary: row.customers,
  }));

  return (
    <InsightCard title={title} meta={t('admin.growth.visual.vsPrior')}>
      <p className={layout.sectionNote}>{t(lead.key, lead.vars)}</p>

      <StatRow columns={4}>
        <StatTile
          label={t('admin.growth.trend.colOrders')}
          value={countText(totals.orders, locale)}
          tone="lead"
        />
        <StatTile
          label={t('admin.growth.trend.new')}
          value={countText(totals.newCustomers, locale)}
          hint={t('admin.growth.trend.customers', {
            count: fmt.countNoun(totals.customers, 'customer'),
          })}
          foot={
            <DeltaBadge
              change={percentChange(totals.newCustomers, before?.totals.newCustomers ?? null)}
              goodWhen="up"
              formatChange={percent}
            />
          }
        />
        <StatTile
          label={t('admin.growth.trend.repeat30')}
          value={rateText(totals.repeatRate30d, t, locale)}
          hint={t('admin.growth.trend.repeat60', { value: rateText(totals.repeatRate60d, t, locale) })}
          foot={
            <DeltaBadge
              change={percentChange(totals.repeatRate30d, before?.totals.repeatRate30d ?? null)}
              goodWhen="up"
              formatChange={percent}
            />
          }
        />
        <StatTile
          label={t('admin.growth.trend.aov')}
          value={moneyText(totals.aovPiasters, t, locale)}
          hint={t('admin.growth.trend.aovFee', { value: moneyText(totals.aovWithFeePiasters, t, locale) })}
          foot={
            <DeltaBadge
              change={percentChange(totals.aovPiasters, before?.totals.aovPiasters ?? null)}
              goodWhen="up"
              formatChange={percent}
            />
          }
        />
      </StatRow>

      <AreaChart
        points={points}
        primaryName={t('admin.growth.visual.ordersByDay')}
        secondaryName={t('admin.growth.visual.customersByDay')}
        formatValue={(value) => countText(value, locale)}
        size="main"
      />
      {totals.newOpen30d > 0 ? (
        <p className={layout.sectionNote}>
          {t('admin.growth.trend.openWindow', {
            count: fmt.countNoun(totals.newOpen30d, 'customerNew'),
          })}
        </p>
      ) : null}

      <InsightDetails>
        <Table plain label={title}>
          <TableHead>
            <TableRow>
              <TableHeaderCell>{t('admin.growth.trend.colDay')}</TableHeaderCell>
              <TableHeaderCell numeric>{t('admin.growth.trend.colOrders')}</TableHeaderCell>
              <TableHeaderCell numeric>{t('admin.growth.trend.colCustomers')}</TableHeaderCell>
              <TableHeaderCell numeric>{t('admin.growth.trend.colNew')}</TableHeaderCell>
              <TableHeaderCell numeric>{t('admin.growth.trend.colRepeatOrders')}</TableHeaderCell>
              <TableHeaderCell numeric>{t('admin.growth.trend.colAov')}</TableHeaderCell>
              <TableHeaderCell numeric>{t('admin.growth.trend.colPerActive')}</TableHeaderCell>
            </TableRow>
          </TableHead>
          <TableBody>
            {byDay.map((row) => (
              <TableRow key={row.day}>
                <TableRowHeader>{formatDay(row.day, locale)}</TableRowHeader>
                <TableCell numeric>{countText(row.orders, locale)}</TableCell>
                <TableCell numeric>{countText(row.customers, locale)}</TableCell>
                <TableCell numeric>{countText(row.newCustomers, locale)}</TableCell>
                <TableCell numeric>{countText(row.repeatOrders, locale)}</TableCell>
                <TableCell numeric>{moneyText(row.aovPiasters, t, locale)}</TableCell>
                <TableCell numeric>{countText(row.ordersPerActive, locale)}</TableCell>
              </TableRow>
            ))}
          </TableBody>
        </Table>
      </InsightDetails>
    </InsightCard>
  );
}
