'use client';

import { AppStaleBanner } from '@/components/ui/AppStaleBanner';
import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { PriceLabel } from '@/components/ui/PriceLabel';
import { useI18n } from '@/i18n';
import { formatDate } from '@/lib/format';
import { ACCOUNT_TYPES, settleDirectionFor } from '../../domain/settlements';
import type { SettlementsState } from '../useSettlements';
import { SettlementsInsight } from './SettlementsInsight';
import { rowActionLabelKey, rowActionVariant, rowShowsAction } from '../row-action';
import { AccountStatementList } from './AccountStatementList';
import { SettleForm } from './SettleForm';
import styles from './settlements.module.css';

export function SettlementsView({ state }: { state: SettlementsState }) {
  const { t, locale } = useI18n();
  const name = (account: { nameAr: string; nameEn: string }) => (locale === 'ar' ? account.nameAr : account.nameEn);

  return (
    <div className={styles.page}>
      <div className={styles.headerRow}>
        <p className={styles.note}>{t('admin.settlements.subtitle')}</p>
        {/* the same secondary Refresh the other money screens carry: without it a
            stale state on this screen can never be entered or cleared by hand */}
        {state.status === 'error' ? null : (
          <Button variant="secondary" onClick={state.reload}>
            {t('common.refresh')}
          </Button>
        )}
      </div>
      {/* A chip claims a filter, so it only appears when there is data to claim
          it for: a first load that failed is the error state and nothing else. */}
      {state.status === 'error' ? null : (
        <div className={styles.tabs} role="group" aria-label={t('admin.settlements.typeLabel')}>
          {ACCOUNT_TYPES.map((type) => (
            <Button
              key={type}
              variant="quiet"
              aria-pressed={state.type === type}
              onClick={() => state.setType(type)}
            >
              {t(`admin.settlements.tab.${type}`)}
            </Button>
          ))}
        </div>
      )}

      {state.stale ? <AppStaleBanner /> : null}
      {state.status === 'loading' ? <p className={styles.note}>{t('common.loading')}</p> : null}
      {state.status === 'error' ? (
        <>
          <EmptyState
            title={t(
              state.loadFailure === 'notAllowed'
                ? 'admin.settlements.error.notAllowed'
                : 'admin.settlements.error.load',
            )}
            hint={t(
              state.loadFailure === 'notAllowed'
                ? 'admin.settlements.error.notAllowedHint'
                : 'admin.settlements.error.loadHint',
            )}
          />
          <Button variant="secondary" onClick={state.reload}>
            {t('common.retry')}
          </Button>
        </>
      ) : null}
      {state.status === 'ready' && state.accounts.length === 0 ? (
        <EmptyState title={t(`admin.settlements.${state.type}.empty`)} hint={t('admin.settlements.emptyHint')} />
      ) : null}

      {state.status === 'ready' && state.accounts.length > 0 ? (
        <>
          <SettlementsInsight state={state} />
          <ul className={styles.list}>
            {state.accounts.map((account) => {
              const active = state.selected?.accountId === account.accountId;
              const direction = settleDirectionFor(state.type, account.balancePiasters);
              return (
                <li key={account.accountId} className={styles.row}>
                  <div className={styles.identity}>
                    <span className={styles.name}>{name(account)}</span>
                    <span className={styles.meta}>
                      {account.lastSettledAt ? (
                        <>
                          {t('admin.settlements.lastSettledLabel')}{' '}
                          {/* the day is a Latin run of its own, or an Arabic
                              sentence reverses it into 2026-12-05 */}
                          <span dir="ltr">{formatDate(account.lastSettledAt.slice(0, 10), locale)}</span>
                        </>
                      ) : (
                        t('admin.settlements.neverSettled')
                      )}
                    </span>
                  </div>
                  <span className={styles.balance}>
                    <PriceLabel piasters={account.balancePiasters} />
                  </span>
                  {rowShowsAction(state.type, account.balancePiasters, active) ? (
                    <Button
                      variant={rowActionVariant(active)}
                      onClick={() => state.select(active ? null : account.accountId)}
                    >
                      {t(rowActionLabelKey(active, direction))}
                    </Button>
                  ) : null}
                  {active ? (
                    <div className={styles.detail}>
                      <SettleForm state={state} />
                      <h2 className={styles.detailTitle}>{t('admin.settlements.statementTitle')}</h2>
                      <AccountStatementList state={state} />
                    </div>
                  ) : null}
                </li>
              );
            })}
          </ul>
        </>
      ) : null}
    </div>
  );
}
