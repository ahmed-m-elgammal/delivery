'use client';

// Admin vendors list (tasks.md 3.3, read-only slice).
import { AdminShell } from '@/components/ui/AdminShell';
import { Button } from '@/components/ui/Button';
import { AdminTopBar } from '@/features/admin-shell/presentation/components/AdminTopBar';
import { useAdminSession } from '@/features/admin-shell/presentation/useAdminSession';
import { VendorsView } from '@/features/admin-vendors/presentation/components/VendorsView';
import { useAdminVendors } from '@/features/admin-vendors/presentation/useAdminVendors';
import { useI18n } from '@/i18n';

export default function AdminVendorsPage() {
  const { t } = useI18n();
  const session = useAdminSession();
  const state = useAdminVendors();

  return (
    <AdminShell activeKey="vendors" onSignOut={session.signOut}>
      <AdminTopBar
        title={t('admin.vendors.title')}
        subtitle={t('admin.vendors.subtitle')}
        session={session}
        actions={
          // the same secondary Refresh the other screens carry: without it the
          // stale state on this screen can never be entered
          <Button variant="secondary" onClick={state.reload}>
            {t('common.refresh')}
          </Button>
        }
      />
      <VendorsView state={state} />
    </AdminShell>
  );
}
