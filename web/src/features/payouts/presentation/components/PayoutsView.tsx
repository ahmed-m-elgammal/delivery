'use client';

import { InsightCard, InsightLead } from '@/components/insight/Insight';
import { AppStaleBanner } from '@/components/ui/AppStaleBanner';
import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { PriceLabel } from '@/components/ui/PriceLabel';
import { formatDate, formatMoney, formatPlural } from '@/lib/format';
import { useI18n } from '@/i18n';
import type { PayoutsState } from '../usePayouts';
import { payoutsLead } from '../plain-payouts';
import styles from './payouts.module.css';

export function PayoutsView({ state }: { state: PayoutsState }) {
  const { t, locale } = useI18n();
  const { totals } = state;
  const lead = payoutsLead(totals, {
    money: (piasters) => formatMoney(piasters, locale, t('common.egp')),
  });

  if (state.status === 'loading') {
    return (
      <div className={styles.page}>
        <p className={styles.subtitle}>{t('common.loading')}</p>
      </div>
    );
  }
  if (state.status === 'error') {
    return (
      <div className={styles.page}>
        <EmptyState title={t('payouts.error')} hint={t('payouts.errorHint')} />
        <Button variant="secondary" onClick={state.reload}>
          {t('common.retry')}
        </Button>
      </div>
    );
  }

  return (
    <div className={styles.page}>
      <header className={styles.header}>
        <p className={styles.subtitle}>{t('payouts.subtitle')}</p>
        {/* the same secondary Refresh the other screens carry: a vendor reading
            a money figure needs a way to re-read it without reloading the tab */}
        <Button variant="secondary" onClick={state.reload}>
          {t('payouts.refresh')}
        </Button>
      </header>

      {state.stale ? <AppStaleBanner /> : null}

      <InsightCard title={t('vendor.plain.payouts.summaryTitle')}>
        <InsightLead
          lead={t(
            lead.key,
            lead.vars,
          )}
          means={t('vendor.plain.payouts.means')}
        />
      </InsightCard>

      <section className={`${styles.card} ${styles.hero}`}>
        <span className={styles.heroLabel}>{t('payouts.balanceLabel')}</span>
        <span className={styles.heroValue}>
          <PriceLabel piasters={totals.balancePiasters} />
        </span>
        <span className={styles.detail}>{t('payouts.balanceHint')}</span>
      </section>

      <section className={styles.card}>
        <h2 className={styles.cardTitle}>{t('payouts.breakdownTitle')}</h2>
        <p className={styles.hint}>{t('vendor.plain.payouts.section.breakdown')}</p>
        <ul className={styles.breakdown}>
          <li className={styles.breakdownRow}>
            <span className={styles.breakdownLabel}>{t('payouts.foodLine')}</span>
            <span className={styles.breakdownValue}>
              <PriceLabel piasters={totals.foodPiasters} />
            </span>
          </li>
          {state.adjustments.map((adjustment) => (
            <li key={adjustment.id} className={styles.breakdownRow}>
              <span className={styles.breakdownLabel}>
                <span>{adjustment.note || t('payouts.adjustmentOther')}</span>
                <span className={styles.breakdownMeta}>
                  {adjustment.orderCode ? (
                    <>
                      <span dir="ltr">{adjustment.orderCode}</span>
                      {' · '}
                    </>
                  ) : null}
                  {formatDate(adjustment.at, locale)}
                </span>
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
        <p className={styles.hint}>{t('payouts.noCommission')}</p>
        <p className={styles.hint}>{t('payouts.notCounted')}</p>
      </section>

      <section className={styles.card}>
        <h2 className={styles.cardTitle}>{t('payouts.settlementsTitle')}</h2>
        <p className={styles.hint}>{t('vendor.plain.payouts.section.settlements')}</p>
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
        <p className={styles.hint}>{t('vendor.plain.payouts.section.statement')}</p>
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
              <span className={styles.amount}>
                <span className={styles.amountLabel}>{t('payouts.columnNet')}</span>
                <span className={styles.amountValue}>
                  <PriceLabel piasters={row.foodPiasters} />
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
          {state.moreFailed ? (
            // the rows above are current; only the next page is missing
            <p className={styles.detail}>
              {t('admin.orders.loadMoreFailed')}{' '}
              <Button variant="ghost" onClick={state.loadMore}>
                {t('common.retry')}
              </Button>
            </p>
          ) : state.hasMore ? (
            <Button variant="secondary" disabled={state.loadingMore} onClick={state.loadMore}>
              {state.loadingMore ? t('common.working') : t('payouts.loadMore')}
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
