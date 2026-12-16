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
  moneySplit,
  chronological,
  earlierDayCount,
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
  const split = moneySplit(today);
  // Any money at all on the day, in either direction: a negative platform
  // take still has figures worth printing.
  const hasSplitFigures = split.vendors !== 0 || split.riders !== 0 || split.marketak !== 0;
  // The dots are the bar's legend: they only mean something while the bar is
  // drawn. On a negative day the bar is gone, so the accent moves onto the
  // figure that needs the eye instead of marking a legend that is not there.
  const showsBar = hasSplitFigures && split.total > 0 && split.marketak >= 0;
  const splitRows = [
    { id: 'vendors', label: t('admin.money.split.vendors'), value: split.vendors },
    { id: 'riders', label: t('admin.money.split.riders'), value: split.riders },
    { id: 'marketak', label: t('admin.money.split.marketak'), value: split.marketak },
  ];
  const windowDays = earlierDayCount(overview);
  // a percentage with no window says nothing, so the deltas name what they
  // are measured against; with a single day shown there is nothing to name
  const deltaWindow =
    windowDays >= 2 ? t('admin.overview.deltaWindow', { days: countNoun(t, locale, windowDays, 'lastDays') }) : undefined;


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
            readout="none"
          />
        </InsightCard>

        <InsightCard title={t('admin.money.split.title')}>
          {/* The bar only when every segment is a real share of what customers
              paid. A negative platform take is a real day - promos can cost
              more than the commission - and drawing it would need a made-up
              width, so that day gets the rows and a sentence instead. The
              numbers never disagree with the picture because there is no
              picture to disagree with. */}
          {showsBar ? (
            <div className={styles.splitBar} aria-hidden="true">
              {splitRows.map((stop) => (
                <span
                  key={stop.id}
                  className={
                    stop.id === 'marketak' ? `${styles.splitSeg} ${styles.splitSegLead}` : styles.splitSeg
                  }
                  style={{ flexGrow: Math.max(stop.value, 0) }}
                />
              ))}
            </div>
          ) : (
            <p className={layout.sectionNote}>
              {t(split.marketak < 0 ? 'admin.money.split.negative' : 'admin.money.split.empty')}
            </p>
          )}
          {hasSplitFigures ? (
            <ul className={styles.splitRows}>
              {splitRows.map((stop) => (
                <li key={stop.id} className={styles.splitRow}>
                  {showsBar ? (
                    <span
                      className={stop.id === 'marketak' ? styles.splitDotLead : styles.splitDot}
                      aria-hidden="true"
                    />
                  ) : null}
                  <span className={styles.splitLabel}>{stop.label}</span>
                  <span
                    className={
                      !showsBar && stop.id === 'marketak' ? styles.splitValueLead : styles.splitValue
                    }
                  >
                    {money(stop.value)}
                  </span>
                  {split.marketak >= 0 ? (
                    <span className={styles.splitShare}>
                      {percent(Math.round((stop.value / split.total) * 100))}
                    </span>
                  ) : null}
                </li>
              ))}
            </ul>
          ) : null}
        </InsightCard>
      </div>
    </>
  );
}
