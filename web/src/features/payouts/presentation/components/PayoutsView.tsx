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
  // The page on screen may hold only orders: the server also answers with the
  // last payout that went out, so a shopkeeper always sees last night's money.
  const payouts = state.settlements.length > 0
    ? state.settlements
    : state.lastSettlement
      ? [state.lastSettlement]
      : [];
  const payoutsFromServerOnly = state.settlements.length === 0 && state.lastSettlement !== null;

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
          {t('common.refresh')}
        </Button>
      </header>

      {state.stale ? <AppStaleBanner /> : null}

      <InsightCard title={t('vendor.plain.payouts.summaryTitle')}>
        <InsightLead lead={t(lead.key, lead.vars)} means={t('vendor.plain.payouts.means')} />
      </InsightCard>

      <section className={`${styles.card} ${styles.hero}`}>
        <span className={styles.heroLabel}>{t('payouts.balanceLabel')}</span>
        <span className={styles.heroValue}>
          <PriceLabel piasters={totals.balancePiasters} />
        </span>
        <span className={styles.detail}>{t('payouts.balanceHint')}</span>
        <span className={styles.detail}>{t('payouts.paydayLine')}</span>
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
          {totals.refusalPiasters !== 0 ? (
            <li className={styles.breakdownRow}>
              <span className={styles.breakdownLabel}>{t('payouts.refusedLine')}</span>
              <span className={styles.breakdownValue}>
                <PriceLabel piasters={totals.refusalPiasters} />
              </span>
            </li>
          ) : null}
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
          {totals.settledPiasters !== 0 ? (
            <li className={styles.breakdownRow}>
              <span className={styles.breakdownLabel}>{t('payouts.settledLine')}</span>
              <span className={styles.breakdownValue}>
                <PriceLabel piasters={-totals.settledPiasters} />
              </span>
            </li>
          ) : null}
          <li className={`${styles.breakdownRow} ${styles.breakdownTotal}`}>
            <span className={styles.breakdownLabel}>{t('payouts.balanceLabel')}</span>
            <span className={styles.breakdownValue}>
              <PriceLabel piasters={totals.balancePiasters} />
            </span>
          </li>
        </ul>
        <p className={styles.hint}>{t('payouts.noCommission')}</p>
        {totals.refusalPiasters !== 0 ? (
          <p className={styles.hint}>{t('payouts.refusedNote')}</p>
        ) : null}
        <p className={styles.hint}>{t('payouts.notCounted')}</p>
      </section>

      <section className={styles.card}>
        <h2 className={styles.cardTitle}>{t('payouts.settlementsTitle')}</h2>
        <p className={styles.hint}>{t('vendor.plain.payouts.section.settlements')}</p>
        <p className={styles.hint}>{t('payouts.settlementsHint')}</p>
        {payouts.length === 0 ? (
          <p className={styles.emptyLine}>{t('payouts.settlementsEmpty')}</p>
        ) : (
          <>
            <ul className={styles.settlements}>
              {payouts.map((settlement) => (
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
            {payoutsFromServerOnly ? (
              <p className={styles.hint}>{t('payouts.olderPayouts')}</p>
            ) : null}
          </>
        )}
      </section>

      <section className={styles.card}>
        <h2 className={styles.cardTitle}>{t('payouts.statementTitle')}</h2>
        <p className={styles.hint}>{t('vendor.plain.payouts.section.statement')}</p>
        <ul className={styles.statement}>
          {state.visible.map((row) => (
            <li key={row.id} className={styles.row}>
              <span className={styles.rowHead}>
                <span className={styles.orderCode} dir="ltr">
                  {row.orderCode}
                </span>
                <span className={styles.rowMeta}>
                  <span className={styles.detail}>{formatDate(row.at, locale)}</span>
                  {row.refused ? (
                    <span className={styles.tag}>{t('payouts.statementRefused')}</span>
                  ) : null}
                </span>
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
