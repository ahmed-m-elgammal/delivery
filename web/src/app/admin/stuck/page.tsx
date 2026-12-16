'use client';

// Admin stuck orders: the parts past their step's limit right now.
import { AdminShell } from '@/components/ui/AdminShell';
import { AdminTopBar } from '@/features/admin-shell/presentation/components/AdminTopBar';
import { useAdminSession } from '@/features/admin-shell/presentation/useAdminSession';
import { StuckView } from '@/features/admin-ops/presentation/components/StuckView';
import { useAdminStuck } from '@/features/admin-ops/presentation/useAdminStuck';
import { useI18n } from '@/i18n';

export default function AdminStuckPage() {
  const { t } = useI18n();
  const session = useAdminSession();
  const state = useAdminStuck();

  return (
    <AdminShell activeKey="stuck" onSignOut={session.signOut}>
      <AdminTopBar title={t('admin.stuck.title')}
        subtitle={t('admin.stuck.subtitle')} session={session} />
      <StuckView state={state} />
    </AdminShell>
  );
}
