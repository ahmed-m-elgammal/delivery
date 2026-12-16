'use client';

// Admin settings and feature flags (tasks.md 3.10): every Rule 5 value, with change history.
import { AdminShell } from '@/components/ui/AdminShell';
import { AdminTopBar } from '@/features/admin-shell/presentation/components/AdminTopBar';
import { useAdminSession } from '@/features/admin-shell/presentation/useAdminSession';
import { SettingsView } from '@/features/settings/presentation/components/SettingsView';
import { useAdminSettings } from '@/features/settings/presentation/useAdminSettings';
import { useI18n } from '@/i18n';

export default function AdminSettingsPage() {
  const { t } = useI18n();
  const session = useAdminSession();
  const state = useAdminSettings();

  return (
    <AdminShell activeKey="settings" onSignOut={session.signOut}>
      <AdminTopBar title={t('admin.settings.title')}
        subtitle={t('admin.settings.subtitle')} session={session} />
      <SettingsView state={state} />
    </AdminShell>
  );
}
