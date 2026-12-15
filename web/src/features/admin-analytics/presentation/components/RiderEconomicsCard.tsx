'use client';

// Q8: what each platform rider collected, earned and cost the platform. The
// ranking is the list this screen reads second; the full row set stays folded.
import { BarList, type BarItem } from '@/components/charts/BarList';
import { EmptyState } from '@/components/ui/EmptyState';
import { PriceLabel } from '@/components/ui/PriceLabel';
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
import { formatCount } from '@/lib/format';
import { countNoun } from '../../../admin-ops/domain/counts-copy';
import type { RiderEconomics } from '../../domain/analytics';
import { moneyText, plainFormat } from '../cell-text';
import { ridersLead } from '../plain-analytics';

/** Q8: what each platform rider collected, earned and cost the platform. */
export function RiderEconomicsCard({ economics }: { economics: RiderEconomics }) {
  const { t, locale } = useI18n();
  const fmt = plainFormat(t, locale);
  const lead = ridersLead(economics, fmt, t, locale);
  const earners: BarItem[] = [...economics.riders]
    .sort((a, b) => b.earningsPiasters - a.earningsPiasters)
    .slice(0, 8)
    .map((rider) => ({
      id: rider.riderId,
      label: rider.name,
      value: rider.earningsPiasters,
      note: countNoun(t, locale, rider.deliveries, 'delivery'),
    }));

  return (
    <InsightCard title={t('admin.analytics.riders.title')} meta={t(`admin.analytics.period.${economics.period}`)}>
      {economics.riders.length === 0 ? (
        <EmptyState title={t('admin.analytics.riders.empty')} hint={t('admin.analytics.riders.emptyHint')} />
      ) : (
        <>
          <p className={layout.sectionNote}>{t(lead.key, lead.vars)}</p>
          <h3 className={layout.eyebrow}>{t('admin.analytics.riders.earnersTitle')}</h3>
          <BarList
            items={earners}
            formatValue={(value) => moneyText(value, t, locale)}
            emptyLabel={t('admin.analytics.riders.empty')}
          />
          <InsightDetails>
            <Table plain label={t('admin.analytics.riders.title')}>
              <TableHead>
                <TableRow>
                  <TableHeaderCell>{t('admin.analytics.riders.colRider')}</TableHeaderCell>
                  <TableHeaderCell numeric>{t('admin.analytics.riders.colDeliveries')}</TableHeaderCell>
                  <TableHeaderCell numeric>{t('admin.analytics.riders.colFees')}</TableHeaderCell>
                  <TableHeaderCell numeric>{t('admin.analytics.riders.colEarnings')}</TableHeaderCell>
                  <TableHeaderCell numeric>{t('admin.analytics.riders.colCommission')}</TableHeaderCell>
                  <TableHeaderCell numeric>{t('admin.analytics.riders.colCashHeld')}</TableHeaderCell>
                </TableRow>
              </TableHead>
              <TableBody>
                {economics.riders.map((rider) => (
                  <TableRow key={rider.riderId}>
                    <TableRowHeader>{rider.name}</TableRowHeader>
                    <TableCell numeric>{formatCount(rider.deliveries, locale)}</TableCell>
                    <TableCell numeric>
                      <PriceLabel piasters={rider.feesCollectedPiasters} />
                    </TableCell>
                    <TableCell numeric>
                      <PriceLabel piasters={rider.earningsPiasters} />
                    </TableCell>
                    <TableCell numeric>
                      <PriceLabel piasters={rider.commissionPiasters} />
                    </TableCell>
                    <TableCell numeric>
                      <PriceLabel piasters={rider.cashHeldPiasters} />
                    </TableCell>
                  </TableRow>
                ))}
              </TableBody>
            </Table>
            <p className={layout.sectionNote}>{t('admin.analytics.riders.note')}</p>
          </InsightDetails>
        </>
      )}
    </InsightCard>
  );
}
