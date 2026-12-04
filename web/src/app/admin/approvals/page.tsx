'use client';

// Admin queue for menu proposals vendors sent in. Approve puts the item on the
// live menu; reject closes it. Both run as the signed-in admin, so the server
// refuses anyone who is not one.
import { AppShell } from '@/components/ui/AppShell';
import { ApprovalsView } from '@/features/menu-approvals/presentation/components/ApprovalsView';
import { useMenuApprovals } from '@/features/menu-approvals/presentation/useMenuApprovals';
import { VendorTopBar } from '@/features/session/presentation/components/VendorTopBar';
import { useVendorSession } from '@/features/session/presentation/useVendorSession';
import { useI18n } from '@/i18n';

export default function MenuApprovalsPage() {
  const { t } = useI18n();
  const session = useVendorSession();
  const approvals = useMenuApprovals();

  return (
    <AppShell activeKey="approvals" onSignOut={session.signOut}>
      <VendorTopBar
        title={t('approvals.title')}
        session={session}
        onToggleSound={() => session.toggleSound(() => undefined)}
      />
      <ApprovalsView state={approvals} />
    </AppShell>
  );
}
