'use client';

import { AreaChart, type ChartPoint } from '@/components/charts/AreaChart';
import { DeltaBadge } from '@/components/charts/DeltaBadge';
import { InsightCard } from '@/components/insight/Insight';
import layout from '@/components/ui/layout.module.css';
import { PriceLabel } from '@/components/ui/PriceLabel';
import { StatRow, StatTile } from '@/components/ui/StatTile';
import { useI18n } from '@/i18n';
import { countNoun } from '../../../admin-ops/domain/counts-copy';
import { formatCount, formatDay, formatDecimal, formatMoney } from '@/lib/format';
import {
  changeVsEarlier,
  chronological,
  earlierDayCount,
  riderShare,
} from '../../domain/overview-insight';
import type { AdminOverview } from '../../domain/overview';
import styles from './overview.module.css';

/** The top of the overview: today's figures, where the money goes, and the last days. */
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
  const rider = riderShare(today);
  const windowDays = earlierDayCount(overview);
  // a percentage with no window says nothing, so the deltas name what they
  // are measured against; with a single day shown there is nothing to name
  const deltaWindow =
    windowDays >= 2 ? t('admin.overview.deltaWindow', { days: countNoun(t, locale, windowDays, 'lastDays') }) : undefined;
  const kept = [
    { id: 'vendors', label: t('admin.money.split.vendors'), value: today.salesPiasters },
    { id: 'riders', label: t('admin.money.split.riders'), value: rider },
    { id: 'marketak', label: t('admin.money.split.marketak'), value: today.incomePiasters },
  ];

  const keptTotal = kept.reduce((sum, stop) => sum + Math.max(stop.value, 0), 0);

  return (
    <>
      <StatRow columns={3}>
        <StatTile
          label={t('admin.overview.sales')}
          value={<PriceLabel piasters={today.salesPiasters} />}
          hint={t('admin.overview.salesHint')}
          tone="lead"
          foot={
            <DeltaBadge
              change={changeVsEarlier(overview, (d) => d.salesPiasters)}
              goodWhen="up"
              formatChange={percent}
              window={deltaWindow}
            />
          }
        />
        <StatTile
          label={t('admin.overview.fees')}
          value={<PriceLabel piasters={today.feesPiasters} />}
          hint={t('admin.overview.feesHint')}
        />
        <StatTile
          label={t('admin.overview.income')}
          value={<PriceLabel piasters={today.incomePiasters} />}
          hint={t('admin.overview.incomeHint', { pct: count(commissionPct) })}
          foot={
            <DeltaBadge
              change={changeVsEarlier(overview, (d) => d.incomePiasters)}
              goodWhen="up"
              formatChange={percent}
              window={deltaWindow}
            />
          }
        />
        <StatTile
          label={t('admin.overview.placed')}
          value={count(today.placed)}
          hint={t('admin.overview.placedHint')}
          foot={
            <DeltaBadge
              change={changeVsEarlier(overview, (d) => d.placed)}
              goodWhen="up"
              formatChange={percent}
              window={deltaWindow}
            />
          }
        />
        <StatTile
          label={t('admin.overview.open')}
          value={count(today.open)}
          hint={t('admin.overview.openHint')}
        />
        <StatTile
          label={t('admin.overview.lost')}
          value={count(today.lost)}
          hint={t('admin.overview.lostHint')}
          tone={today.lost > 0 ? 'alert' : 'default'}
        />
      </StatRow>

      <div className={layout.split}>
        <InsightCard title={t('admin.money.chart.orders')}>
          <AreaChart
            points={orderPoints}
            primaryName={t('admin.money.chart.placed')}
            secondaryName={t('admin.money.chart.delivered')}
            formatValue={count}
            size="main"
          />
        </InsightCard>

        <InsightCard title={t('admin.money.split.title')}>
          {keptTotal > 0 ? (
            <>
              {/* One stacked bar for the shares, then plain rows. A bar mirrors
                  on its own in Arabic and says the split faster than a legend
                  strung along a rule (Ali, 15 Dec). */}
              <div className={styles.splitBar} aria-hidden="true">
                {kept.map((stop) => (
                  <span
                    key={stop.id}
                    className={
                      stop.id === 'marketak' ? `${styles.splitSeg} ${styles.splitSegLead}` : styles.splitSeg
                    }
                    style={{ flexGrow: stop.value }}
                  />
                ))}
              </div>
              <ul className={styles.splitRows}>
                {kept.map((stop) => (
                  <li key={stop.id} className={styles.splitRow}>
                    <span
                      className={stop.id === 'marketak' ? styles.splitDotLead : styles.splitDot}
                      aria-hidden="true"
                    />
                    <span className={styles.splitLabel}>{stop.label}</span>
                    <span className={styles.splitValue}>{money(stop.value)}</span>
                    <span className={styles.splitShare}>
                      {percent(Math.round((stop.value / keptTotal) * 100))}
                    </span>
                  </li>
                ))}
              </ul>
            </>
          ) : (
            <p className={layout.sectionNote}>{t('admin.money.split.empty')}</p>
          )}
        </InsightCard>
      </div>
    </>
  );
}
