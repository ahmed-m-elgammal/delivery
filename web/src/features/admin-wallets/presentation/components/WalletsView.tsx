'use client';

// The Wallets tab: the numbers customers pay, the limits on them, and what each
// one has taken against its limit. Every number and every limit is edited here
// and stored in the settings table; the figures below are read-only, because
// they are what the server already worked out.
import { Button } from '@/components/ui/Button';
import { Callout } from '@/components/ui/Callout';
import { EmptyState } from '@/components/ui/EmptyState';
import { Skeleton } from '@/components/ui/Skeleton';
import layout from '@/components/ui/layout.module.css';
import { useI18n } from '@/i18n';
import type { AdminWalletsState } from '../useAdminWallets';
import { WalletLimitsCard } from './WalletLimitsCard';
import { WalletNumbersCard } from './WalletNumbersCard';
import { WalletUsageSection } from './WalletUsageSection';

export function WalletsView({ state }: { state: AdminWalletsState }) {
  const { t } = useI18n();

  if (state.status === 'loading') {
    return (
      <div className={layout.page}>
        <Skeleton lines={1} />
        <Skeleton lines={6} title={false} />
      </div>
    );
  }

  if (state.status === 'error') {
    return (
      <div className={layout.page}>
        <EmptyState
          title={t('admin.wallets.error.title')}
          hint={t('admin.wallets.error.hint')}
          action={
            <Button variant="secondary" onClick={state.reload}>
              {t('common.retry')}
            </Button>
          }
        />
      </div>
    );
  }

  return (
    <div className={layout.page}>
      {state.values['wallet_customer_payments_enabled'] === true ? null : (
        <Callout tone="info">{t('admin.wallets.switchOff')}</Callout>
      )}
      <WalletNumbersCard state={state} />
      <WalletLimitsCard state={state} />
      <WalletUsageSection state={state} />
    </div>
  );
}
