'use client';

// Admin queue for menu proposals vendors sent in. Approve puts the item on the
// live menu; reject closes it. Both run as the signed-in admin, so the server
// refuses anyone who is not one.
import { AdminShell } from '@/components/ui/AdminShell';
import { Button } from '@/components/ui/Button';
import { AdminTopBar } from '@/features/admin-shell/presentation/components/AdminTopBar';
import { useAdminSession } from '@/features/admin-shell/presentation/useAdminSession';
import { ApprovalsView } from '@/features/menu-approvals/presentation/components/ApprovalsView';
import { useMenuApprovals } from '@/features/menu-approvals/presentation/useMenuApprovals';
import { useI18n } from '@/i18n';

export default function MenuApprovalsPage() {
  const { t } = useI18n();
  const session = useAdminSession();
  const approvals = useMenuApprovals();

  return (
    <AdminShell activeKey="approvals" onSignOut={session.signOut}>
      <AdminTopBar
        title={t('approvals.title')}
        subtitle={t('approvals.subtitle')}
        session={session}
        actions={
          <Button variant="secondary" onClick={() => void approvals.reload()}>
            {t('common.refresh')}
          </Button>
        }
      />
      <ApprovalsView state={approvals} />
    </AdminShell>
  );
}
