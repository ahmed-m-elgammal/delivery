'use client';

import { BarList } from '@/components/charts/BarList';
import { EmptyState } from '@/components/ui/EmptyState';
import { PriceLabel } from '@/components/ui/PriceLabel';
import { StatRow, StatTile } from '@/components/ui/StatTile';
import { Tabs, panelId, tabId } from '@/components/ui/Tabs';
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
import { formatCount, formatDate, formatMoney } from '@/lib/format';
import { costliest, refusalOwed } from '../../domain/ops-insight';
import { REFUSAL_GROUPS, type RefusalCost, type RefusalGroup } from '../../domain/ops';
import { refusalLead, refusalTop } from '../../domain/counts-copy';

/** Q6: what refusals cost, grouped by customer or by rider. */
export function RefusalCostCard({
  refusal,
  group,
  onGroup,
}: {
  refusal: RefusalCost;
  group: RefusalGroup;
  onGroup: (group: RefusalGroup) => void;
}) {
  const { t, locale } = useI18n();
  const money = (piasters: number) => formatMoney(piasters, locale, t('common.egp'));
  const ranked = costliest(refusal.rows);
  const top = ranked[0];
  const owed = refusalOwed(refusal);

  return (
    <InsightCard title={t('admin.ops.refusal.title')} meta={t(`admin.ops.period.${refusal.period}`)}>
      <Tabs
        idBase="refusal-group"
        label={t('admin.ops.refusal.groupLabel')}
        activeKey={group}
        onSelect={(key) => onGroup(key as RefusalGroup)}
        items={REFUSAL_GROUPS.map((option) => ({
          key: option,
          label: t(`admin.ops.refusal.group.${option}`),
        }))}
      />

      <div
        role="tabpanel"
        id={panelId('refusal-group', group)}
        aria-labelledby={tabId('refusal-group', group)}
      >

      {refusal.total.count === 0 ? (
        <EmptyState title={t('admin.ops.refusal.empty')} hint={t('admin.ops.refusal.emptyHint')} />
      ) : (
        <>
          <p className={layout.sectionNote}>
            {refusalLead(
              t,
              locale,
              refusal.total.count,
              money(owed),
              money(refusal.total.paidToVendorsPiasters),
            )}
            {top
              ? ` ${refusalTop(t, locale, group, {
                  name: top.name,
                  value: money(top.feeDebtPiasters + top.foodDebtPiasters),
                  count: top.count,
                })}`
              : ''}
          </p>

          <StatRow columns={4}>
            <StatTile
              label={t('admin.ops.refusal.count')}
              value={formatCount(refusal.total.count, locale)}
              tone="lead"
            />
            <StatTile
              label={t('admin.ops.refusal.feeDebt')}
              value={<PriceLabel piasters={refusal.total.feeDebtPiasters} />}
            />
            <StatTile
              label={t('admin.ops.refusal.foodDebt')}
              value={<PriceLabel piasters={refusal.total.foodDebtPiasters} />}
            />
            <StatTile
              label={t('admin.ops.refusal.paidToVendors')}
              value={<PriceLabel piasters={refusal.total.paidToVendorsPiasters} />}
            />
          </StatRow>

          <h3 className={layout.eyebrow}>{t(`admin.opsplain.refusal.bars.${group}`)}</h3>
          <BarList
            items={ranked.slice(0, 8).map((row) => ({
              id: row.key,
              label: row.name,
              value: row.feeDebtPiasters + row.foodDebtPiasters,
            }))}
            formatValue={money}
            emptyLabel={t('admin.ops.refusal.empty')}
          />

          <InsightDetails>
            <Table plain label={t('admin.ops.refusal.title')}>
              <TableHead>
                <TableRow>
                  <TableHeaderCell>
                    {t(group === 'rider' ? 'admin.ops.refusal.colRider' : 'admin.ops.refusal.colCustomer')}
                  </TableHeaderCell>
                  <TableHeaderCell numeric>{t('admin.ops.refusal.count')}</TableHeaderCell>
                  <TableHeaderCell numeric>{t('admin.ops.refusal.feeDebt')}</TableHeaderCell>
                  <TableHeaderCell numeric>{t('admin.ops.refusal.foodDebt')}</TableHeaderCell>
                  <TableHeaderCell>{t('admin.ops.refusal.colOldest')}</TableHeaderCell>
                </TableRow>
              </TableHead>
              <TableBody>
                {refusal.rows.map((row) => (
                  <TableRow key={row.key}>
                    <TableRowHeader>{row.name}</TableRowHeader>
                    <TableCell numeric>{formatCount(row.count, locale)}</TableCell>
                    <TableCell numeric>
                      <PriceLabel piasters={row.feeDebtPiasters} />
                    </TableCell>
                    <TableCell numeric>
                      <PriceLabel piasters={row.foodDebtPiasters} />
                    </TableCell>
                    <TableCell>
                      {row.oldestAt
                        ? formatDate(row.oldestAt.slice(0, 10), locale)
                        : t('admin.ops.noValue')}
                    </TableCell>
                  </TableRow>
                ))}
              </TableBody>
            </Table>
            <p className={layout.sectionNote}>{t('admin.ops.refusal.note')}</p>
            {group === 'rider' ? (
              <p className={layout.sectionNote}>{t('admin.ops.refusal.riderNote')}</p>
            ) : null}
          </InsightDetails>
        </>
      )}
      </div>
    </InsightCard>
  );
}
