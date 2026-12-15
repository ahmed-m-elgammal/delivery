'use client';

// Admin admins: who holds the admin role, and the invite that adds the next one.
// The role write is grant_admin() (0192); the account is created by the
// invite-admin edge function, because that needs a key a browser must not hold.
import { AdminShell } from '@/components/ui/AdminShell';
import { AdminTopBar } from '@/features/admin-shell/presentation/components/AdminTopBar';
import { useAdminSession } from '@/features/admin-shell/presentation/useAdminSession';
import { AdminsView } from '@/features/admin-admins/presentation/components/AdminsView';
import { useAdminAdmins } from '@/features/admin-admins/presentation/useAdminAdmins';
import { useI18n } from '@/i18n';

export default function AdminAdminsPage() {
  const { t } = useI18n();
  const session = useAdminSession();
  const state = useAdminAdmins();

  return (
    <AdminShell activeKey="admins" onSignOut={session.signOut}>
      <AdminTopBar title={t('admin.admins.title')} session={session} />
      <AdminsView state={state} />
    </AdminShell>
  );
}
