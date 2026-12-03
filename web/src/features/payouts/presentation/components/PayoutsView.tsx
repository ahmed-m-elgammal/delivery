'use client';

import { Button } from '@/components/ui/Button';
import { PriceLabel } from '@/components/ui/PriceLabel';
import { formatDate, formatPlural } from '@/lib/format';
import { useI18n } from '@/i18n';
import { netPiasters } from '../../domain/payouts';
import type { PayoutsState } from '../usePayouts';
import styles from './payouts.module.css';

export function PayoutsView({ state }: { state: PayoutsState }) {
  const { t, locale } = useI18n();
  const { totals } = state;

  return (
    <div className={styles.page}>
      <header className={styles.header}>
        <p className={styles.subtitle}>{t('payouts.subtitle')}</p>
      </header>

      <section className={`${styles.card} ${styles.hero}`}>
        <span className={styles.heroLabel}>{t('payouts.balanceLabel')}</span>
        <span className={styles.heroValue}>
          <PriceLabel piasters={totals.balancePiasters} />
        </span>
        <span className={styles.detail}>{t('payouts.balanceHint')}</span>
      </section>

      <section className={styles.card}>
        <h2 className={styles.cardTitle}>{t('payouts.breakdownTitle')}</h2>
        <ul className={styles.breakdown}>
          <li className={styles.breakdownRow}>
            <span className={styles.breakdownLabel}>{t('payouts.foodLine')}</span>
            <span className={styles.breakdownValue}>
              <PriceLabel piasters={totals.foodPiasters} />
            </span>
          </li>
          <li className={styles.breakdownRow}>
            <span className={styles.breakdownLabel}>{t('payouts.commissionLine')}</span>
            <span className={styles.breakdownValue}>
              <PriceLabel piasters={-totals.commissionPiasters} />
            </span>
          </li>
          {state.adjustments.map((adjustment) => (
            <li key={adjustment.id} className={styles.breakdownRow}>
              <span className={styles.breakdownLabel}>
                {t(adjustment.noteKey)}
                {' · '}
                {formatDate(adjustment.at, locale)}
              </span>
              <span className={styles.breakdownValue}>
                <PriceLabel piasters={adjustment.amountPiasters} />
              </span>
            </li>
          ))}
          <li className={styles.breakdownRow}>
            <span className={styles.breakdownLabel}>{t('payouts.settledLine')}</span>
            <span className={styles.breakdownValue}>
              <PriceLabel piasters={-totals.settledPiasters} />
            </span>
          </li>
          <li className={`${styles.breakdownRow} ${styles.breakdownTotal}`}>
            <span className={styles.breakdownLabel}>{t('payouts.balanceLabel')}</span>
            <span className={styles.breakdownValue}>
              <PriceLabel piasters={totals.balancePiasters} />
            </span>
          </li>
        </ul>
        <p className={styles.hint}>{t('payouts.notCounted')}</p>
      </section>

      <section className={styles.card}>
        <h2 className={styles.cardTitle}>{t('payouts.settlementsTitle')}</h2>
        <p className={styles.hint}>{t('payouts.settlementsHint')}</p>
        {state.settlements.length === 0 ? (
          <p className={styles.emptyLine}>{t('payouts.settlementsEmpty')}</p>
        ) : (
          <ul className={styles.settlements}>
            {state.settlements.map((settlement) => (
              <li key={settlement.id} className={styles.settlementRow}>
                <span className={styles.settlementDate}>
                  {t('payouts.settledOn', { date: formatDate(settlement.settledAt, locale) })}
                </span>
                <span className={styles.settlementAmount}>
                  <PriceLabel piasters={settlement.amountPiasters} />
                </span>
              </li>
            ))}
          </ul>
        )}
      </section>

      <section className={styles.card}>
        <h2 className={styles.cardTitle}>{t('payouts.statementTitle')}</h2>
        <p className={styles.hint}>{t('payouts.statementHint')}</p>
        <ul className={styles.statement}>
          {state.visible.map((row) => (
            <li key={row.id} className={styles.row}>
              <span className={styles.rowHead}>
                <span className={styles.orderCode} dir="ltr">
                  {row.orderCode}
                </span>
                <span className={styles.detail}>{formatDate(row.at, locale)}</span>
              </span>
              <span className={styles.amounts}>
                <span className={styles.amount}>
                  <span className={styles.amountLabel}>{t('payouts.columnFood')}</span>
                  <span className={styles.amountValue}>
                    <PriceLabel piasters={row.foodPiasters} />
                  </span>
                </span>
                <span className={styles.amount}>
                  <span className={styles.amountLabel}>{t('payouts.columnCommission')}</span>
                  <span className={styles.amountValue}>
                    <PriceLabel piasters={-row.commissionPiasters} />
                  </span>
                </span>
                <span className={styles.amount}>
                  <span className={styles.amountLabel}>{t('payouts.columnNet')}</span>
                  <span className={styles.amountValue}>
                    <PriceLabel piasters={netPiasters(row)} />
                  </span>
                </span>
              </span>
            </li>
          ))}
        </ul>
        <div className={styles.statementFooter}>
          <span className={styles.detail}>
            {formatPlural(state.visible.length, locale, t, {
              one: 'payouts.rows.one',
              two: 'payouts.rows.two',
              few: 'payouts.rows.few',
              many: 'payouts.rows.many',
            })}
          </span>
          {state.hasMore ? (
            <Button variant="secondary" onClick={state.loadMore}>
              {t('payouts.loadMore')}
            </Button>
          ) : (
            <span className={styles.detail}>{t('payouts.allShown')}</span>
          )}
        </div>
      </section>

      <p className={styles.footerHint}>{t('payouts.support')}</p>
    </div>
  );
}
