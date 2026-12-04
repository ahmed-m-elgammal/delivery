'use client';

import { Button } from '@/components/ui/Button';
import { EmptyState } from '@/components/ui/EmptyState';
import { PriceLabel } from '@/components/ui/PriceLabel';
import { useI18n } from '@/i18n';
import { formatDate } from '@/lib/format';
import { ACCOUNT_TYPES } from '../../domain/settlements';
import type { SettlementsState } from '../useSettlements';
import { AccountStatementList } from './AccountStatementList';
import { SettleForm } from './SettleForm';
import styles from './settlements.module.css';

export function SettlementsView({ state }: { state: SettlementsState }) {
  const { t, locale } = useI18n();
  const name = (account: { nameAr: string; nameEn: string }) => (locale === 'ar' ? account.nameAr : account.nameEn);

  return (
    <div className={styles.page}>
      <p className={styles.note}>{t('admin.settlements.subtitle')}</p>
      <div className={styles.tabs} role="group" aria-label={t('admin.settlements.typeLabel')}>
        {ACCOUNT_TYPES.map((type) => (
          <Button
            key={type}
            variant={state.type === type ? 'primary' : 'secondary'}
            aria-pressed={state.type === type}
            onClick={() => state.setType(type)}
          >
            {t(`admin.settlements.tab.${type}`)}
          </Button>
        ))}
      </div>

      {state.status === 'loading' ? <p className={styles.note}>{t('common.loading')}</p> : null}
      {state.status === 'error' ? (
        <>
          <EmptyState title={t('admin.settlements.error.load')} hint={t('admin.settlements.error.loadHint')} />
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
          <section className={styles.hero}>
            <span className={styles.heroLabel}>{t(`admin.settlements.${state.type}.total`)}</span>
            <span className={styles.heroValue}>
              <PriceLabel piasters={state.outstanding} />
            </span>
          </section>
          <ul className={styles.list}>
            {state.accounts.map((account) => {
              const active = state.selected?.accountId === account.accountId;
              return (
                <li key={account.accountId} className={styles.row}>
                  <div className={styles.identity}>
                    <span className={styles.name}>{name(account)}</span>
                    <span className={styles.meta}>
                      {account.lastSettledAt
                        ? t('admin.settlements.lastSettled', { date: formatDate(account.lastSettledAt.slice(0, 10), locale) })
                        : t('admin.settlements.neverSettled')}
                    </span>
                  </div>
                  <span className={styles.balance}>
                    <PriceLabel piasters={account.balancePiasters} />
                  </span>
                  <Button
                    variant={active ? 'primary' : 'secondary'}
                    aria-pressed={active}
                    onClick={() => state.select(active ? null : account.accountId)}
                  >
                    {t(active ? 'admin.settlements.close' : 'admin.settlements.open')}
                  </Button>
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
