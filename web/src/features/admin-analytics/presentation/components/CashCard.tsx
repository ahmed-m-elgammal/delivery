'use client';

// Q1, Q3 and Q15: where the cash is right now. The four figures sit on one row
// so they can be compared, the riders holding it are the list, and the vendors
// waiting for a payout stay folded: a memo, not money in trouble.
import { Callout } from '@/components/ui/Callout';
import { EmptyState } from '@/components/ui/EmptyState';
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
import { formatClock, formatCount } from '@/lib/format';
import { countNoun } from '../../../admin-ops/domain/counts-copy';
import { cashIsEmpty, type CashPosition } from '../../domain/analytics';
import { plainFormat } from '../cell-text';
import { cashLead, cashWorstHolder } from '../plain-analytics';

export function CashCard({ cash }: { cash: CashPosition }) {
  const { t, locale } = useI18n();
  const fmt = plainFormat(t, locale);
  const ageText = (hours: number | null) =>
    hours === null
      ? t('admin.analytics.cash.noAge')
      : t('admin.analytics.cash.age', { hours: formatCount(hours, locale) });
  const lead = cashLead(cash, fmt);
  const worst = cashWorstHolder(cash, fmt);
  const atRisk = cash.atRisk.totalPiasters > 0;

  return (
    <>
      <StatRow columns={4}>
        <StatTile
          label={t('admin.analytics.cash.riderCash')}
          value={<PriceLabel piasters={cash.totals.riderCashPiasters} />}
          hint={t('admin.analytics.cash.riderCashHint')}
          tone="lead"
        />
        <StatTile
          label={t('admin.analytics.cash.vendorOwed')}
          value={<PriceLabel piasters={cash.totals.vendorOwedPiasters} />}
          hint={t('admin.analytics.cash.vendorOwedHint')}
        />
        <StatTile
          label={t('admin.analytics.cash.customerDebt')}
          value={<PriceLabel piasters={cash.totals.customerDebtPiasters} />}
          hint={t('admin.analytics.cash.customerDebtHint', {
            count: countNoun(t, locale, cash.customers.count, 'customer'),
          })}
        />
        <StatTile
          label={t('admin.analytics.cash.atRisk')}
          value={<PriceLabel piasters={cash.atRisk.totalPiasters} />}
          hint={t('admin.analytics.cash.atRiskHint', {
            hours: formatCount(cash.atRisk.ageHours, locale),
          })}
          tone={atRisk ? 'alert' : 'default'}
        />
      </StatRow>

      {atRisk ? (
        <Callout tone="warning" title={t('admin.analytics.cash.atRisk')}>
          {t('admin.analytics.cash.atRiskRiders')}{' '}
          <PriceLabel piasters={cash.atRisk.riderCashPiasters} /> ·{' '}
          {t('admin.analytics.cash.atRiskCustomers')}{' '}
          <PriceLabel piasters={cash.atRisk.customerDebtPiasters} />
        </Callout>
      ) : null}

      <InsightCard
        title={t('admin.analytics.cash.title')}
        meta={t('admin.analytics.cash.asOf', { time: formatClock(cash.asOf, locale) })}
      >
        <p className={layout.sectionNote}>
          {t(lead.key, lead.vars)}
          {worst ? ` ${t(worst.key, worst.vars)}` : ''}
        </p>

        {cashIsEmpty(cash) ? (
          <EmptyState title={t('admin.analytics.cash.empty')} hint={t('admin.analytics.cash.emptyHint')} />
        ) : (
          <>
            <h3 className={layout.eyebrow}>{t('admin.analytics.cash.ridersTitle')}</h3>
            {cash.riders.length === 0 ? (
              <p className={layout.sectionNote}>{t('admin.analytics.cash.noRiders')}</p>
            ) : (
              <Table plain label={t('admin.analytics.cash.ridersTitle')}>
                <TableHead>
                  <TableRow>
                    <TableHeaderCell>{t('admin.analytics.cash.colRider')}</TableHeaderCell>
                    <TableHeaderCell numeric>{t('admin.analytics.cash.colBalance')}</TableHeaderCell>
                    <TableHeaderCell>{t('admin.analytics.cash.colAge')}</TableHeaderCell>
                    <TableHeaderCell numeric>{t('admin.analytics.cash.colOpenParts')}</TableHeaderCell>
                  </TableRow>
                </TableHead>
                <TableBody>
                  {cash.riders.map((rider) => (
                    <TableRow key={rider.riderId}>
                      <TableRowHeader>{rider.name}</TableRowHeader>
                      <TableCell numeric>
                        <PriceLabel piasters={rider.balancePiasters} />
                      </TableCell>
                      <TableCell>{ageText(rider.ageHours)}</TableCell>
                      <TableCell numeric>{formatCount(rider.openParts, locale)}</TableCell>
                    </TableRow>
                  ))}
                </TableBody>
              </Table>
            )}

            <InsightDetails>
              <h3 className={layout.eyebrow}>{t('admin.analytics.cash.vendorsTitle')}</h3>
              {cash.vendors.length === 0 ? (
                <p className={layout.sectionNote}>{t('admin.analytics.cash.noVendors')}</p>
              ) : (
                <Table plain label={t('admin.analytics.cash.vendorsTitle')}>
                  <TableHead>
                    <TableRow>
                      <TableHeaderCell>{t('admin.analytics.cash.colVendor')}</TableHeaderCell>
                      <TableHeaderCell numeric>{t('admin.analytics.cash.colBalance')}</TableHeaderCell>
                      <TableHeaderCell>{t('admin.analytics.cash.colAge')}</TableHeaderCell>
                    </TableRow>
                  </TableHead>
                  <TableBody>
                    {cash.vendors.map((vendor) => (
                      <TableRow key={vendor.vendorId}>
                        <TableRowHeader>
                          {locale === 'ar' ? vendor.nameAr : vendor.nameEn}
                        </TableRowHeader>
                        <TableCell numeric>
                          <PriceLabel piasters={vendor.balancePiasters} />
                        </TableCell>
                        <TableCell>{ageText(vendor.ageHours)}</TableCell>
                      </TableRow>
                    ))}
                  </TableBody>
                </Table>
              )}
              <p className={layout.sectionNote}>{t('admin.analytics.cash.note')}</p>
            </InsightDetails>
          </>
        )}
      </InsightCard>
    </>
  );
}
