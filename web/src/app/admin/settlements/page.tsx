'use client';

// Admin cash settlement: what each rider owes Marketak and what Marketak owes each vendor.
import { AdminShell } from '@/components/ui/AdminShell';
import { AdminTopBar } from '@/features/admin-shell/presentation/components/AdminTopBar';
import { useAdminSession } from '@/features/admin-shell/presentation/useAdminSession';
import { SettlementsView } from '@/features/admin-settlements/presentation/components/SettlementsView';
import { useSettlements } from '@/features/admin-settlements/presentation/useSettlements';
import { useI18n } from '@/i18n';

export default function AdminSettlementsPage() {
  const { t } = useI18n();
  const session = useAdminSession();
  const state = useSettlements();

  return (
    <AdminShell activeKey="settlements" onSignOut={session.signOut}>
      <AdminTopBar title={t('admin.settlements.title')}
        subtitle={t('admin.settlements.subtitle')} session={session} />
      <SettlementsView state={state} />
    </AdminShell>
  );
}
