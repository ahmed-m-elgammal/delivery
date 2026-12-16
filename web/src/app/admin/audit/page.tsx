'use client';

// Admin audit log: what each admin did, newest first (read-only).
import { AdminShell } from '@/components/ui/AdminShell';
import { AdminTopBar } from '@/features/admin-shell/presentation/components/AdminTopBar';
import { useAdminSession } from '@/features/admin-shell/presentation/useAdminSession';
import { AuditView } from '@/features/admin-audit/presentation/components/AuditView';
import { useAdminAudit } from '@/features/admin-audit/presentation/useAdminAudit';
import { useI18n } from '@/i18n';

export default function AdminAuditPage() {
  const { t } = useI18n();
  const session = useAdminSession();
  const state = useAdminAudit();

  return (
    <AdminShell activeKey="audit" onSignOut={session.signOut}>
      <AdminTopBar title={t('admin.audit.title')}
        subtitle={t('admin.audit.subtitle')} session={session} />
      <AuditView state={state} />
    </AdminShell>
  );
}
