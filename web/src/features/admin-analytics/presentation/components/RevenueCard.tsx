'use client';

import { AreaChart, type ChartPoint } from '@/components/charts/AreaChart';
import { DeltaBadge } from '@/components/charts/DeltaBadge';
import { PriceLabel } from '@/components/ui/PriceLabel';
import { useI18n } from '@/i18n';
import { formatCount, formatDate, formatDay, formatMoney } from '@/lib/format';
import { percentChange } from '../../../admin-growth/domain/previous-compare';
import { SectionLead } from '../../../admin-growth/presentation/components/SectionLead';
import type { Revenue, RiderEconomics } from '../../domain/analytics';
import { percentFormat, plainFormat } from '../cell-text';
import { revenueBestDay, revenueLead, riderPayRemainder } from '../plain-analytics';
import { KpiTile } from './KpiTile';
import styles from './analytics.module.css';

/** Q2: what the platform kept in the window, and what is missing from that number. */
export function RevenueCard({ revenue, economics }: { revenue: Revenue; economics?: RiderEconomics }) {
  const { t, locale } = useI18n();
  const fmt = plainFormat(t, locale);
  const percent = percentFormat(t, locale);
  const before = revenue.previous;
  // rider pay the riders card cannot attribute to a rider: vendor riders, or
  // riders who have left. Shown only when there is some, so the two cards
  // explain themselves on the day they stop agreeing.
  const unallocated = economics ? riderPayRemainder(revenue, economics) : null;
  const chronological = [...revenue.byDay].reverse();
  const points: ChartPoint[] = chronological.map((row) => ({
    label: formatDay(row.day, locale),
    value: row.netPiasters,
    secondary: row.commissionPiasters,
  }));

  return (
    <section className={styles.card}>
      <header className={styles.cardHead}>
        <h2 className={styles.cardTitle}>{t('admin.analytics.revenue.title')}</h2>
        <span className={styles.cardMeta}>{t(`admin.analytics.period.${revenue.period}`)}</span>
      </header>

      <SectionLead
        lead={revenueLead(revenue, fmt)}
        names={revenueBestDay(revenue, (day) => formatDay(day, locale), fmt)}
        means={t('admin.plain.analytics.revenue.means')}
      />

      <div className={styles.tiles}>
        <KpiTile
          label={t('admin.analytics.revenue.net')}
          value={<PriceLabel piasters={revenue.netPiasters} />}
          hint={t('admin.analytics.revenue.netHint')}
          delta={
            <DeltaBadge
              change={percentChange(revenue.netPiasters, before?.netPiasters ?? null)}
              goodWhen="up"
              formatChange={percent}
            />
          }
        />
        <KpiTile
          label={t('admin.analytics.revenue.commission')}
          value={<PriceLabel piasters={revenue.commissionPiasters} />}
          hint={t('admin.analytics.revenue.commissionHint')}
          delta={
            <DeltaBadge
              change={percentChange(revenue.commissionPiasters, before?.commissionPiasters ?? null)}
              goodWhen="up"
              formatChange={percent}
            />
          }
        />
        <KpiTile
          label={t('admin.analytics.revenue.promo')}
          value={<PriceLabel piasters={Math.abs(revenue.promoCostPiasters)} />}
          hint={t('admin.analytics.revenue.promoHint')}
          delta={
            <DeltaBadge
              change={percentChange(
                Math.abs(revenue.promoCostPiasters),
                before ? Math.abs(before.promoCostPiasters) : null,
              )}
              goodWhen="down"
              formatChange={percent}
            />
          }
        />
        <KpiTile
          label={t('admin.analytics.revenue.fees')}
          value={<PriceLabel piasters={revenue.deliveryFeesPiasters} />}
          hint={t('admin.analytics.revenue.feesHint')}
        />
        <KpiTile
          label={t('admin.analytics.revenue.earnings')}
          value={<PriceLabel piasters={revenue.riderEarningsPiasters} />}
          hint={t('admin.analytics.revenue.earningsHint')}
        />
      </div>

      {unallocated !== null ? (
        <p className={styles.note}>
          {t('admin.analytics.revenue.earningsRemainder', {
            amount: formatMoney(unallocated, locale, t('common.egp')),
          })}
        </p>
      ) : null}

      {points.length > 1 ? (
        <AreaChart
          points={points}
          primaryName={t('admin.analytics.revenue.net')}
          secondaryName={t('admin.analytics.revenue.commission')}
          // the points carry piasters: printing them as pounds read 100x too high
          formatValue={(value) => formatMoney(value, locale, t('common.egp'))}
        />
      ) : null}

      <details className={styles.details}>
        <summary className={styles.detailsSummary}>{t('admin.charts.details')}</summary>
        <dl className={styles.memos}>
          <div className={styles.memo}>
            <dt>{t('admin.analytics.revenue.refusal')}</dt>
            <dd><PriceLabel piasters={revenue.refusalCommissionPiasters} /></dd>
          </div>
          <div className={styles.memo}>
            <dt>{t('admin.analytics.revenue.ownRider')}</dt>
            <dd><PriceLabel piasters={revenue.ownRiderFeesUnrecordedPiasters} /></dd>
          </div>
          <div className={styles.memo}>
            <dt>{t('admin.analytics.revenue.held')}</dt>
            <dd>{formatCount(revenue.held, locale)}</dd>
          </div>
        </dl>
        <div className={styles.tableWrap}>
          <table className={styles.table}>
            <thead>
              <tr>
                <th scope="col">{t('admin.analytics.revenue.colDay')}</th>
                <th scope="col">{t('admin.analytics.revenue.commission')}</th>
                <th scope="col">{t('admin.analytics.revenue.promo')}</th>
                <th scope="col">{t('admin.analytics.revenue.net')}</th>
              </tr>
            </thead>
            <tbody>
              {revenue.byDay.map((day) => (
                <tr key={day.day}>
                  <th scope="row">{formatDate(day.day, locale)}</th>
                  <td><PriceLabel piasters={day.commissionPiasters} /></td>
                  <td><PriceLabel piasters={day.promoCostPiasters} /></td>
                  <td><PriceLabel piasters={day.netPiasters} /></td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
        <p className={styles.note}>{t('admin.analytics.revenue.noteRefusal')}</p>
        <p className={styles.note}>{t('admin.analytics.revenue.noteOwnRider')}</p>
        <p className={styles.note}>{t('admin.analytics.revenue.noteHeld')}</p>
      </details>
    </section>
  );
}
