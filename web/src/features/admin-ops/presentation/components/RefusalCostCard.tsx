'use client';

import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { PriceLabel } from '@/components/ui/PriceLabel';
import { useI18n } from '@/i18n';
import { formatCount, formatDate } from '@/lib/format';
import { REFUSAL_GROUPS, type RefusalCost, type RefusalGroup } from '../../domain/ops';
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

  return (
    <section className={styles.card}>
      <header className={styles.cardHead}>
        <h2 className={styles.cardTitle}>{t('admin.ops.refusal.title')}</h2>
        <span className={styles.cardMeta}>{t(`admin.ops.period.${refusal.period}`)}</span>
      </header>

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

      <div className={styles.tiles}>
        <div className={styles.tile}>
          <span className={styles.tileLabel}>{t('admin.ops.refusal.count')}</span>
          <span className={styles.tileValue}>{formatCount(refusal.total.count, locale)}</span>
        </div>
        <div className={styles.tile}>
          <span className={styles.tileLabel}>{t('admin.ops.refusal.feeDebt')}</span>
          <span className={styles.tileValue}><PriceLabel piasters={refusal.total.feeDebtPiasters} /></span>
        </div>
        <div className={styles.tile}>
          <span className={styles.tileLabel}>{t('admin.ops.refusal.foodDebt')}</span>
          <span className={styles.tileValue}><PriceLabel piasters={refusal.total.foodDebtPiasters} /></span>
        </div>
        <div className={styles.tile}>
          <span className={styles.tileLabel}>{t('admin.ops.refusal.paidToVendors')}</span>
          <span className={styles.tileValue}><PriceLabel piasters={refusal.total.paidToVendorsPiasters} /></span>
        </div>
      </div>

      <p className={styles.note}>{t('admin.ops.refusal.note')}</p>
      {group === 'rider' ? <p className={styles.note}>{t('admin.ops.refusal.riderNote')}</p> : null}

      {refusal.rows.length === 0 ? (
        <EmptyState title={t('admin.ops.refusal.empty')} hint={t('admin.ops.refusal.emptyHint')} />
      ) : (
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
      )}
    </section>
  );
}
