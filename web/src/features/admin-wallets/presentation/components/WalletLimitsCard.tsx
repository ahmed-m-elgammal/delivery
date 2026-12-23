'use client';

// The limits card: what one number may take in a day and in a month. Two rows
// and one note, because the caps apply to each number separately and that is the
// thing an admin gets wrong when he changes them.
import { useI18n } from '@/i18n';
import { keysOfCard } from '../../domain/wallets';
import type { AdminWalletsState } from '../useAdminWallets';
import { WalletCard } from './WalletCard';
import { WalletField } from './WalletField';

export function WalletLimitsCard({ state }: { state: AdminWalletsState }) {
  const { t } = useI18n();
  return (
    <WalletCard
      id="wallets-limits"
      card="limits"
      titleKey="admin.wallets.limits.title"
      hintKey="admin.wallets.limits.hint"
      note={t('admin.wallets.limits.note')}
      state={state}
    >
      {keysOfCard('limits').map((item) => (
        <WalletField
          key={item.key}
          item={item}
          rule={state.rules[item.key]}
          value={state.values[item.key]}
          draft={state.draftFor(item)}
          error={state.errorFor(item)}
          disabled={state.isSaving('limits')}
          onChange={(draft) => state.setDraft(item, draft)}
        />
      ))}
    </WalletCard>
  );
}
