'use client';

// Admin dispatch: demand by hour and weekday, and the parts waiting for a rider.
import { AdminShell } from '@/components/ui/AdminShell';
import { AdminTopBar } from '@/features/admin-shell/presentation/components/AdminTopBar';
import { useAdminSession } from '@/features/admin-shell/presentation/useAdminSession';
import { DispatchView } from '@/features/admin-ops/presentation/components/DispatchView';
import { useAdminDispatch } from '@/features/admin-ops/presentation/useAdminDispatch';
import { useI18n } from '@/i18n';

export default function AdminDispatchPage() {
  const { t } = useI18n();
  const session = useAdminSession();
  const state = useAdminDispatch();

  return (
    <AdminShell activeKey="dispatch" onSignOut={session.signOut}>
      <AdminTopBar title={t('admin.dispatch.title')}
        subtitle={t('admin.dispatch.subtitle')} session={session} />
      <DispatchView state={state} />
    </AdminShell>
  );
}
