'use client';

// Admin wallet queue: the messages the gateway phone received that no order has
// claimed. Attach one to its order, or dismiss it with a reason (0238).
import { AdminShell } from '@/components/ui/AdminShell';
import { Button } from '@/components/ui/Button';
import { AdminTopBar } from '@/features/admin-shell/presentation/components/AdminTopBar';
import { useAdminSession } from '@/features/admin-shell/presentation/useAdminSession';
import { WalletView } from '@/features/admin-wallet/presentation/components/WalletView';
import { useAdminWallet } from '@/features/admin-wallet/presentation/useAdminWallet';
import { useI18n } from '@/i18n';

export default function AdminWalletPage() {
  const { t } = useI18n();
  const session = useAdminSession();
  const wallet = useAdminWallet();

  return (
    <AdminShell activeKey="wallet" onSignOut={session.signOut}>
      <AdminTopBar
        title={t('admin.wallet.title')}
        subtitle={t('admin.wallet.subtitle')}
        session={session}
        actions={
          <Button variant="secondary" onClick={wallet.reload}>
            {t('common.refresh')}
          </Button>
        }
      />
      <WalletView state={wallet} />
    </AdminShell>
  );
}
