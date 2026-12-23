'use client';

// The numbers card: the wallet customers pay, the second number behind it, and
// the switch that decides whether they see either. Every one of them is a row in
// the settings table; nothing on this card is a constant.
import { useI18n } from '@/i18n';
import { keysOfCard } from '../../domain/wallets';
import type { AdminWalletsState } from '../useAdminWallets';
import { WalletCard } from './WalletCard';
import { WalletField } from './WalletField';

export function WalletNumbersCard({ state }: { state: AdminWalletsState }) {
  const { t } = useI18n();
  return (
    <WalletCard
      id="wallets-numbers"
      card="numbers"
      titleKey="admin.wallets.numbers.title"
      hintKey="admin.wallets.numbers.hint"
      state={state}
    >
      {keysOfCard('numbers').map((item) => (
        <WalletField
          key={item.key}
          item={item}
          rule={state.rules[item.key]}
          value={state.values[item.key]}
          draft={state.draftFor(item)}
          error={state.errorFor(item)}
          disabled={state.isSaving('numbers')}
          onChange={(draft) => state.setDraft(item, draft)}
        />
      ))}
    </WalletCard>
  );
}
