'use client';

import { BarList } from '@/components/charts/BarList';
import { InsightCard } from '@/components/insight/Insight';
import { StatRow, StatTile } from '@/components/ui/StatTile';
import { useI18n } from '@/i18n';
import { formatCount, formatMoney } from '@/lib/format';
import { largest, owing } from '../../domain/settlements-insight';
import type { SettlementsState } from '../useSettlements';

const RANK_LIMIT = 8;

/** The money at the top of the screen: what is still to settle, how many
 *  accounts hold it, and the balances that point the other way. */
export function SettlementsInsight({ state }: { state: SettlementsState }) {
  const { t, locale } = useI18n();
  const type = state.type;
  const money = (piasters: number) => formatMoney(piasters, locale, t('common.egp'));
  const nameOf = (account: { nameAr: string; nameEn: string }) =>
    locale === 'ar' ? account.nameAr : account.nameEn;
  const waiting = owing(state.accounts);
  const top = largest(state.accounts);
  // balances below zero are the other direction: Marketak pays them out
  const owedOut = state.accounts.reduce((total, account) => total + Math.min(0, account.balancePiasters), 0);

  return (
    <>
      <StatRow columns={3}>
        <StatTile
          label={t(`admin.settlements.${type}.total`)}
          value={money(state.outstanding)}
          tone="lead"
          hint={
            top
              ? t(`admin.money.settle.${type}.names`, {
                  name: nameOf(top),
                  amount: money(top.balancePiasters),
                })
              : t(`admin.money.settle.${type}.leadZero`)
          }
        />
        <StatTile
          label={t('admin.settlements.tileAccounts')}
          value={formatCount(waiting.length, locale)}
          hint={t('admin.money.settle.ofAll', { all: formatCount(state.accounts.length, locale) })}
        />
        <StatTile
          label={t('admin.settlements.tileOwed')}
          value={money(Math.abs(owedOut))}
          hint={t('admin.settlements.tileOwedHint')}
          tone={owedOut < 0 ? 'alert' : 'default'}
        />
      </StatRow>

      <InsightCard title={t(`admin.money.settle.${type}.title`)} meta={t('admin.settlements.topMeta')}>
        <BarList
          items={waiting.slice(0, RANK_LIMIT).map((account) => ({
            id: account.accountId,
            label: nameOf(account),
            value: account.balancePiasters,
          }))}
          formatValue={money}
          emptyLabel={t('admin.money.settle.rankEmpty')}
        />
      </InsightCard>
    </>
  );
}
