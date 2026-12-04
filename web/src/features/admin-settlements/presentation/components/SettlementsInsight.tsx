'use client';

import { BarList } from '@/components/charts/BarList';
import { InsightCard, InsightLead, InsightTile, InsightTiles } from '@/components/insight/Insight';
import { useI18n } from '@/i18n';
import { formatAmountFromPiasters, formatCount } from '@/lib/format';
import { largest, owing } from '../../domain/settlements-insight';
import type { SettlementsState } from '../useSettlements';

const RANK_LIMIT = 8;

/** The story above the account list: how much is waiting, who holds the most, and a ranked bar. */
export function SettlementsInsight({ state }: { state: SettlementsState }) {
  const { t, locale } = useI18n();
  const type = state.type;
  const money = (piasters: number) => t('admin.money.egp', { value: formatAmountFromPiasters(piasters, locale) });
  const nameOf = (account: { nameAr: string; nameEn: string }) => (locale === 'ar' ? account.nameAr : account.nameEn);
  const waiting = owing(state.accounts);
  const top = largest(state.accounts);

  return (
    <InsightCard title={t(`admin.money.settle.${type}.title`)}>
      <InsightLead
        lead={
          top
            ? t(`admin.money.settle.${type}.lead`, {
                total: money(state.outstanding),
                waiting: formatCount(waiting.length, locale),
                all: formatCount(state.accounts.length, locale),
              })
            : t(`admin.money.settle.${type}.leadZero`)
        }
        names={
          top
            ? t(`admin.money.settle.${type}.names`, { name: nameOf(top), amount: money(top.balancePiasters) })
            : null
        }
        means={t(`admin.money.settle.${type}.means`)}
      />
      <InsightTiles>
        <InsightTile label={t(`admin.settlements.${type}.total`)} value={money(state.outstanding)} />
        <InsightTile
          label={t(`admin.money.settle.${type}.waitingLabel`)}
          value={formatCount(waiting.length, locale)}
          hint={t('admin.money.settle.ofAll', { all: formatCount(state.accounts.length, locale) })}
        />
      </InsightTiles>
      {waiting.length > 0 ? (
        <BarList
          items={waiting.slice(0, RANK_LIMIT).map((account) => ({
            id: account.accountId,
            label: nameOf(account),
            value: account.balancePiasters,
          }))}
          formatValue={money}
          emptyLabel={t('admin.money.settle.rankEmpty')}
        />
      ) : null}
    </InsightCard>
  );
}
