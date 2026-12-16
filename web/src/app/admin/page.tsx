'use client';

// Admin area root: the numbers (tasks.md 3.11, first slice).
import { AdminShell } from '@/components/ui/AdminShell';
import { AdminTopBar } from '@/features/admin-shell/presentation/components/AdminTopBar';
import { useAdminSession } from '@/features/admin-shell/presentation/useAdminSession';
import { OverviewView } from '@/features/admin-overview/presentation/components/OverviewView';
import { useAdminOverview } from '@/features/admin-overview/presentation/useAdminOverview';
import { useI18n } from '@/i18n';
import { formatDate } from '@/lib/format';

export default function AdminOverviewPage() {
  const { t, locale } = useI18n();
  const session = useAdminSession();
  const state = useAdminOverview();
  // The day the figures are for rides in the header, where a console says what
  // it is showing, instead of as a sentence opening the page.
  const subtitle =
    state.status === 'ready'
      ? t('admin.overview.subtitle', { date: formatDate(state.overview.today.day, locale) })
      : undefined;

  return (
    <AdminShell activeKey="overview" onSignOut={session.signOut}>
      <AdminTopBar title={t('admin.overview.title')} subtitle={subtitle} session={session} />
      <OverviewView state={state} />
    </AdminShell>
  );
}
