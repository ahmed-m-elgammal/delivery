'use client';

import { AreaChart, type ChartPoint } from '@/components/charts/AreaChart';
import { BarList } from '@/components/charts/BarList';
import { DeltaBadge } from '@/components/charts/DeltaBadge';
import { InsightCard, InsightCharts, InsightLead, InsightTile, InsightTiles } from '@/components/insight/Insight';
import { PriceLabel } from '@/components/ui/PriceLabel';
import { useI18n } from '@/i18n';
import { formatCount, formatDay, formatDecimal, formatMoney } from '@/lib/format';
import {
  changeVsEarlier,
  chronological,
  earlierDayCount,
  leadKind,
  riderShare,
} from '../../domain/overview-insight';
import type { AdminOverview } from '../../domain/overview';

/** The top of the overview: the story of today, its figures and the last days as charts. */
export function OverviewInsight({ overview }: { overview: AdminOverview }) {
  const { t, locale } = useI18n();
  const { today, commissionPct } = overview;
  const money = (piasters: number) => formatMoney(piasters, locale, t('common.egp'));
  const count = (value: number) => formatCount(value, locale);
  const percent = (value: number) => t('admin.money.percent', { value: formatDecimal(value, locale) });
  const days = chronological(overview);
  const orderPoints: ChartPoint[] = days.map((day) => ({
    label: formatDay(day.day, locale),
    value: day.placed,
    secondary: day.delivered,
  }));
  const incomePoints: ChartPoint[] = days.map((day) => ({
    label: formatDay(day.day, locale),
    value: day.incomePiasters,
  }));
  const rider = riderShare(today);
  const windowDays = earlierDayCount(overview);
  // a percentage with no window says nothing, so the deltas name what they
  // are measured against; with a single day shown there is nothing to name
  const deltaWindow =
    windowDays >= 2 ? t('admin.overview.deltaWindow', { days: count(windowDays) }) : undefined;
  const kept = [
    { id: 'vendors', label: t('admin.money.split.vendors'), value: today.salesPiasters },
    { id: 'riders', label: t('admin.money.split.riders'), value: rider },
    { id: 'marketak', label: t('admin.money.split.marketak'), value: today.incomePiasters },
  ];

  return (
    <>
      <InsightCard title={t('admin.overview.todayTitle')} meta={t('admin.money.vsEarlier')}>
        <InsightLead
          lead={
            leadKind(today) === 'none'
              ? t('admin.money.lead.none', { placed: count(today.placed) })
              : t('admin.money.lead.some', {
                  placed: count(today.placed),
                  delivered: count(today.delivered),
                  sales: money(today.salesPiasters),
                  income: money(today.incomePiasters),
                })
          }
          names={
            today.feesPiasters > 0
              ? t('admin.money.names', {
                  fees: money(today.feesPiasters),
                  rider: money(rider),
                  income: money(today.incomePiasters),
                })
              : null
          }
          means={t('admin.money.means')}
        />
        <InsightTiles>
          <InsightTile
            label={t('admin.overview.placed')}
            value={count(today.placed)}
            hint={t('admin.overview.placedHint')}
            tone="quiet"
            delta={
              <DeltaBadge
                change={changeVsEarlier(overview, (d) => d.placed)}
                goodWhen="up"
                formatChange={percent}
                window={deltaWindow}
              />
            }
          />
          <InsightTile
            label={t('admin.overview.open')}
            value={count(today.open)}
            hint={t('admin.overview.openHint')}
            tone="quiet"
          />
          <InsightTile
            label={t('admin.overview.lost')}
            value={count(today.lost)}
            hint={t('admin.overview.lostHint')}
            tone={today.lost > 0 ? 'alert' : 'quiet'}
          />
          <InsightTile
            label={t('admin.overview.sales')}
            value={<PriceLabel piasters={today.salesPiasters} />}
            hint={t('admin.overview.salesHint')}
            tone="lead"
            delta={
              <DeltaBadge
                change={changeVsEarlier(overview, (d) => d.salesPiasters)}
                goodWhen="up"
                formatChange={percent}
                window={deltaWindow}
              />
            }
          />
          <InsightTile
            label={t('admin.overview.fees')}
            value={<PriceLabel piasters={today.feesPiasters} />}
            hint={t('admin.overview.feesHint')}
            tone="lead"
          />
          <InsightTile
            label={t('admin.overview.income')}
            value={<PriceLabel piasters={today.incomePiasters} />}
            hint={t('admin.overview.incomeHint', { pct: count(commissionPct) })}
            tone="lead"
            delta={
              <DeltaBadge
                change={changeVsEarlier(overview, (d) => d.incomePiasters)}
                goodWhen="up"
                formatChange={percent}
                window={deltaWindow}
              />
            }
          />
        </InsightTiles>
      </InsightCard>

      <InsightCard title={t('admin.money.split.title')}>
        <BarList items={kept} formatValue={money} emptyLabel={t('admin.money.split.empty')} />
      </InsightCard>

      <InsightCharts>
        <InsightCard title={t('admin.money.chart.orders')}>
          <AreaChart
            points={orderPoints}
            primaryName={t('admin.money.chart.placed')}
            secondaryName={t('admin.money.chart.delivered')}
            formatValue={count}
          />
        </InsightCard>
        <InsightCard title={t('admin.money.chart.income')}>
          <AreaChart points={incomePoints} primaryName={t('admin.money.chart.incomeName')} formatValue={money} />
        </InsightCard>
      </InsightCharts>
    </>
  );
}
