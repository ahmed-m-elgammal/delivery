'use client';

// Admin wallets: the numbers customers pay, the limits on them, and what has
// arrived on each. The values are settings rows, so nothing on this screen is a
// constant in the code.
import { AdminShell } from '@/components/ui/AdminShell';
import { Button } from '@/components/ui/Button';
import { AdminTopBar } from '@/features/admin-shell/presentation/components/AdminTopBar';
import { useAdminSession } from '@/features/admin-shell/presentation/useAdminSession';
import { WalletsView } from '@/features/admin-wallets/presentation/components/WalletsView';
import { useAdminWallets } from '@/features/admin-wallets/presentation/useAdminWallets';
import { useI18n } from '@/i18n';

export default function AdminWalletsPage() {
  const { t } = useI18n();
  const session = useAdminSession();
  const wallets = useAdminWallets();

  return (
    <AdminShell activeKey="wallets" onSignOut={session.signOut}>
      <AdminTopBar
        title={t('admin.wallets.title')}
        subtitle={t('admin.wallets.subtitle')}
        session={session}
        actions={
          <Button variant="secondary" onClick={wallets.reload}>
            {t('common.refresh')}
          </Button>
        }
      />
      <WalletsView state={wallets} />
    </AdminShell>
  );
}
