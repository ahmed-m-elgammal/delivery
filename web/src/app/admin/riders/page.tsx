'use client';

// Admin riders: create riders, approve driver mode, link a rider to a vendor.
import { AdminShell } from '@/components/ui/AdminShell';
import { AdminTopBar } from '@/features/admin-shell/presentation/components/AdminTopBar';
import { useAdminSession } from '@/features/admin-shell/presentation/useAdminSession';
import { RidersView } from '@/features/admin-riders/presentation/components/RidersView';
import { useAdminRiders } from '@/features/admin-riders/presentation/useAdminRiders';
import { useI18n } from '@/i18n';

export default function AdminRidersPage() {
  const { t } = useI18n();
  const session = useAdminSession();
  const state = useAdminRiders();

  return (
    <AdminShell activeKey="riders" onSignOut={session.signOut}>
      <AdminTopBar title={t('admin.riders.title')}
        subtitle={t('admin.riders.subtitle')} session={session} />
      <RidersView state={state} />
    </AdminShell>
  );
}
