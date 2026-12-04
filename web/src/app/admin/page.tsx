'use client';

// Admin area root: the numbers (tasks.md 3.11, first slice).
import { AdminShell } from '@/components/ui/AdminShell';
import { AdminTopBar } from '@/features/admin-shell/presentation/components/AdminTopBar';
import { useAdminSession } from '@/features/admin-shell/presentation/useAdminSession';
import { OverviewView } from '@/features/admin-overview/presentation/components/OverviewView';
import { useAdminOverview } from '@/features/admin-overview/presentation/useAdminOverview';
import { useI18n } from '@/i18n';

export default function AdminOverviewPage() {
  const { t } = useI18n();
  const session = useAdminSession();
  const state = useAdminOverview();

  return (
    <AdminShell activeKey="overview" onSignOut={session.signOut} fixture>
      <AdminTopBar title={t('admin.overview.title')} session={session} />
      <OverviewView state={state} />
    </AdminShell>
  );
}
