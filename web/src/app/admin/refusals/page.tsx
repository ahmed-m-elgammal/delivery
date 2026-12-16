'use client';

// Admin refusals: who refused what, what it cost, who paid, and the policy that
// decides the last of those (0215). Part-level: every row is one decision.
import { AdminShell } from '@/components/ui/AdminShell';
import { AdminTopBar } from '@/features/admin-shell/presentation/components/AdminTopBar';
import { useAdminSession } from '@/features/admin-shell/presentation/useAdminSession';
import { RefusalsView } from '@/features/admin-refusals/presentation/components/RefusalsView';
import { useAdminRefusals } from '@/features/admin-refusals/presentation/useAdminRefusals';
import { useI18n } from '@/i18n';

export default function AdminRefusalsPage() {
  const { t } = useI18n();
  const session = useAdminSession();
  const state = useAdminRefusals();

  return (
    <AdminShell activeKey="refusals" onSignOut={session.signOut}>
      <AdminTopBar
        title={t('admin.refusals.title')}
        subtitle={t('admin.refusals.subtitle')}
        session={session}
      />
      <RefusalsView state={state} />
    </AdminShell>
  );
}
