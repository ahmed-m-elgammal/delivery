'use client';

// Branch screen: where the branch is, the numbers customers and riders call, how
// long the kitchen needs, and the days it does not trade.
import { AppShell } from '@/components/ui/AppShell';
import { BranchView } from '@/features/branch/presentation/components/BranchView';
import { useBranch } from '@/features/branch/presentation/useBranch';
import { VendorTopBar } from '@/features/session/presentation/components/VendorTopBar';
import { useVendorSession } from '@/features/session/presentation/useVendorSession';
import { useI18n } from '@/i18n';

export default function BranchPage() {
  const { t } = useI18n();
  const session = useVendorSession();
  const branch = useBranch(session.vendor.branchId);

  return (
    <AppShell activeKey="branch" onSignOut={session.signOut} fixture>
      <VendorTopBar
        title={t('branch.title')}
        session={session}
        onToggleSound={() => session.toggleSound(() => undefined)}
      />
      <BranchView state={branch} />
    </AppShell>
  );
}
