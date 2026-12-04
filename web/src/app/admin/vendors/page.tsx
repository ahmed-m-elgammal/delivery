'use client';

// Admin vendors list (tasks.md 3.3, read-only slice).
import { AdminShell } from '@/components/ui/AdminShell';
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
    <AdminShell activeKey="vendors" onSignOut={session.signOut} fixture>
      <AdminTopBar title={t('admin.vendors.title')} session={session} />
      <VendorsView state={state} />
    </AdminShell>
  );
}
