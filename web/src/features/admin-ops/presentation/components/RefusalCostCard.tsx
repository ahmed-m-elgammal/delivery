'use client';

import { BarList } from '@/components/charts/BarList';
import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { InsightCard, InsightDetails, InsightLead, InsightTile, InsightTiles } from '@/components/insight/Insight';
import { PriceLabel } from '@/components/ui/PriceLabel';
import { useI18n } from '@/i18n';
import { formatCount, formatDate, formatMoney } from '@/lib/format';
import { costliest, refusalOwed } from '../../domain/ops-insight';
import { REFUSAL_GROUPS, type RefusalCost, type RefusalGroup } from '../../domain/ops';
import { refusalLead, refusalTop } from '../../domain/counts-copy';
import styles from './ops.module.css';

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
      <div className={styles.groupSwitch} role="group" aria-label={t('admin.ops.refusal.groupLabel')}>
        {REFUSAL_GROUPS.map((option) => (
          <Button
            key={option}
            variant={option === group ? 'primary' : 'secondary'}
            aria-pressed={option === group}
            onClick={() => onGroup(option)}
          >
            {t(`admin.ops.refusal.group.${option}`)}
          </Button>
        ))}
      </div>

      {refusal.total.count === 0 ? (
        <EmptyState title={t('admin.ops.refusal.empty')} hint={t('admin.ops.refusal.emptyHint')} />
      ) : (
        <>
          <InsightLead
            lead={refusalLead(t, locale, refusal.total.count, money(owed), money(refusal.total.paidToVendorsPiasters))}
            names={
              top
                ? refusalTop(t, locale, group, {
                    name: top.name,
                    value: money(top.feeDebtPiasters + top.foodDebtPiasters),
                    count: top.count,
                  })
                : null
            }
            means={t('admin.opsplain.refusal.means')}
          />
          <InsightTiles>
            <InsightTile label={t('admin.ops.refusal.count')} value={formatCount(refusal.total.count, locale)} />
            <InsightTile label={t('admin.ops.refusal.feeDebt')} value={<PriceLabel piasters={refusal.total.feeDebtPiasters} />} />
            <InsightTile label={t('admin.ops.refusal.foodDebt')} value={<PriceLabel piasters={refusal.total.foodDebtPiasters} />} />
            <InsightTile label={t('admin.ops.refusal.paidToVendors')} value={<PriceLabel piasters={refusal.total.paidToVendorsPiasters} />} />
          </InsightTiles>
          <h3 className={styles.subTitle}>{t(`admin.opsplain.refusal.bars.${group}`)}</h3>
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
            <p className={styles.note}>{t('admin.ops.refusal.note')}</p>
            {group === 'rider' ? <p className={styles.note}>{t('admin.ops.refusal.riderNote')}</p> : null}
        <div className={styles.tableWrap}>
          <table className={styles.table}>
            <thead>
              <tr>
                <th scope="col">{t(group === 'rider' ? 'admin.ops.refusal.colRider' : 'admin.ops.refusal.colCustomer')}</th>
                <th scope="col">{t('admin.ops.refusal.count')}</th>
                <th scope="col">{t('admin.ops.refusal.feeDebt')}</th>
                <th scope="col">{t('admin.ops.refusal.foodDebt')}</th>
                <th scope="col">{t('admin.ops.refusal.colOldest')}</th>
              </tr>
            </thead>
            <tbody>
              {refusal.rows.map((row) => (
                <tr key={row.key}>
                  <th scope="row">{row.name}</th>
                  <td>{formatCount(row.count, locale)}</td>
                  <td><PriceLabel piasters={row.feeDebtPiasters} /></td>
                  <td><PriceLabel piasters={row.foodDebtPiasters} /></td>
                  <td>{row.oldestAt ? formatDate(row.oldestAt.slice(0, 10), locale) : t('admin.ops.noValue')}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
          </InsightDetails>
        </>
      )}
    </InsightCard>
  );
}
