'use client';

// Q2: what the platform kept in the window. Four figures on one row, then the
// one chart this screen leads with: the net line with the fee share beside it,
// day by day. Everything that explains the number is folded under Details.
import { AreaChart, type ChartPoint } from '@/components/charts/AreaChart';
import { DeltaBadge } from '@/components/charts/DeltaBadge';
import { PriceLabel } from '@/components/ui/PriceLabel';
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
import { formatCount, formatDate, formatDay, formatMoney } from '@/lib/format';
import { percentChange } from '../../../admin-growth/domain/previous-compare';
import type { Revenue, RiderEconomics } from '../../domain/analytics';
import { percentFormat, plainFormat } from '../cell-text';
import { revenueBestDay, revenueLead, riderPayRemainder } from '../plain-analytics';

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
  const lead = revenueLead(revenue, fmt);
  const best = revenueBestDay(revenue, (day) => formatDay(day, locale), fmt);
  const chronological = [...revenue.byDay].reverse();
  const points: ChartPoint[] = chronological.map((row) => ({
    label: formatDay(row.day, locale),
    value: row.netPiasters,
    secondary: row.commissionPiasters,
  }));
  const money = (value: number) => formatMoney(value, locale, t('common.egp'));

  return (
    <InsightCard title={t('admin.analytics.revenue.title')} meta={t(`admin.analytics.period.${revenue.period}`)}>
      <p className={layout.sectionNote}>
        {t(lead.key, lead.vars)}
        {best ? ` ${t(best.key, best.vars)}` : ''}
      </p>

      <StatRow columns={4}>
        <StatTile
          label={t('admin.analytics.revenue.net')}
          value={<PriceLabel piasters={revenue.netPiasters} />}
          hint={t('admin.analytics.revenue.netHint')}
          tone="lead"
          foot={
            <DeltaBadge
              change={percentChange(revenue.netPiasters, before?.netPiasters ?? null)}
              goodWhen="up"
              formatChange={percent}
            />
          }
        />
        <StatTile
          label={t('admin.analytics.revenue.commission')}
          value={<PriceLabel piasters={revenue.commissionPiasters} />}
          hint={t('admin.analytics.revenue.commissionHint')}
          foot={
            <DeltaBadge
              change={percentChange(revenue.commissionPiasters, before?.commissionPiasters ?? null)}
              goodWhen="up"
              formatChange={percent}
            />
          }
        />
        <StatTile
          label={t('admin.analytics.revenue.promo')}
          value={<PriceLabel piasters={Math.abs(revenue.promoCostPiasters)} />}
          hint={t('admin.analytics.revenue.promoHint')}
          foot={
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
        <StatTile
          label={t('admin.analytics.revenue.earnings')}
          value={<PriceLabel piasters={revenue.riderEarningsPiasters} />}
          hint={t('admin.analytics.revenue.earningsHint')}
        />
      </StatRow>

      {unallocated !== null ? (
        <p className={layout.sectionNote}>
          {t('admin.analytics.revenue.earningsRemainder', { amount: money(unallocated) })}
        </p>
      ) : null}

      {points.length > 1 ? (
        <AreaChart
          points={points}
          primaryName={t('admin.analytics.revenue.net')}
          secondaryName={t('admin.analytics.revenue.commission')}
          // the points carry piasters: printing them as pounds read 100x too high
          formatValue={money}
          size="main"
        />
      ) : null}

      <InsightDetails>
        <h3 className={layout.eyebrow}>{t('admin.analytics.revenue.byDayTitle')}</h3>
        <Table plain label={t('admin.analytics.revenue.byDayTitle')}>
          <TableHead>
            <TableRow>
              <TableHeaderCell>{t('admin.analytics.revenue.colDay')}</TableHeaderCell>
              <TableHeaderCell numeric>{t('admin.analytics.revenue.commission')}</TableHeaderCell>
              <TableHeaderCell numeric>{t('admin.analytics.revenue.promo')}</TableHeaderCell>
              <TableHeaderCell numeric>{t('admin.analytics.revenue.net')}</TableHeaderCell>
            </TableRow>
          </TableHead>
          <TableBody>
            {revenue.byDay.map((day) => (
              <TableRow key={day.day}>
                <TableRowHeader>{formatDate(day.day, locale)}</TableRowHeader>
                <TableCell numeric>
                  <PriceLabel piasters={day.commissionPiasters} />
                </TableCell>
                <TableCell numeric>
                  <PriceLabel piasters={Math.abs(day.promoCostPiasters)} />
                </TableCell>
                <TableCell numeric>
                  <PriceLabel piasters={day.netPiasters} />
                </TableCell>
              </TableRow>
            ))}
          </TableBody>
        </Table>
        <dl className={layout.rowWrap}>
          <div className={layout.rowWrap}>
            <dt className={layout.sectionNote}>{t('admin.analytics.revenue.refusal')}</dt>
            <dd>
              <PriceLabel piasters={revenue.refusalCommissionPiasters} />
            </dd>
          </div>
          <div className={layout.rowWrap}>
            <dt className={layout.sectionNote}>{t('admin.analytics.revenue.ownRider')}</dt>
            <dd>
              <PriceLabel piasters={revenue.ownRiderFeesUnrecordedPiasters} />
            </dd>
          </div>
          <div className={layout.rowWrap}>
            <dt className={layout.sectionNote}>{t('admin.analytics.revenue.held')}</dt>
            <dd>{formatCount(revenue.held, locale)}</dd>
          </div>
        </dl>
        <p className={layout.sectionNote}>{t('admin.analytics.revenue.noteRefusal')}</p>
        <p className={layout.sectionNote}>{t('admin.analytics.revenue.noteOwnRider')}</p>
        <p className={layout.sectionNote}>{t('admin.analytics.revenue.noteHeld')}</p>
      </InsightDetails>
    </InsightCard>
  );
}
