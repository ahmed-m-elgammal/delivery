'use client';

// Admin analytics: the money questions (cash, net revenue, rider economics).
import { AdminShell } from '@/components/ui/AdminShell';
import { AdminTopBar } from '@/features/admin-shell/presentation/components/AdminTopBar';
import { useAdminSession } from '@/features/admin-shell/presentation/useAdminSession';
import { AnalyticsView } from '@/features/admin-analytics/presentation/components/AnalyticsView';
import { useAdminAnalytics } from '@/features/admin-analytics/presentation/useAdminAnalytics';
import { useI18n } from '@/i18n';

export default function AdminAnalyticsPage() {
  const { t } = useI18n();
  const session = useAdminSession();
  const state = useAdminAnalytics();

  return (
    <AdminShell activeKey="analytics" onSignOut={session.signOut}>
      <AdminTopBar title={t('admin.analytics.title')}
        subtitle={t('admin.analytics.subtitle')} session={session} />
      <AnalyticsView state={state} />
    </AdminShell>
  );
}
