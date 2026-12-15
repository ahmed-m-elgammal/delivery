'use client';

// Admin operations: order timings, vendor quality and what refusals cost.
import { AdminShell } from '@/components/ui/AdminShell';
import { AdminTopBar } from '@/features/admin-shell/presentation/components/AdminTopBar';
import { useAdminSession } from '@/features/admin-shell/presentation/useAdminSession';
import { OpsView } from '@/features/admin-ops/presentation/components/OpsView';
import { useAdminOps } from '@/features/admin-ops/presentation/useAdminOps';
import { useI18n } from '@/i18n';

export default function AdminOpsPage() {
  const { t } = useI18n();
  const session = useAdminSession();
  const state = useAdminOps();

  return (
    <AdminShell activeKey="ops" onSignOut={session.signOut}>
      <AdminTopBar title={t('admin.ops.title')}
        subtitle={t('admin.ops.subtitle')} session={session} />
      <OpsView state={state} />
    </AdminShell>
  );
}
