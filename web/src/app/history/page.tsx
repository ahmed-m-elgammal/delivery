'use client';

// The day's orders and the reconcile (tasks.md 4.15): what sold, what is still
// open, what was lost, and whose hand the cash is in.
import { AppShell } from '@/components/ui/AppShell';
import { HistoryView } from '@/features/orders/presentation/components/HistoryView';
import { useOrderHistory } from '@/features/orders/presentation/useOrderHistory';
import { VendorTopBar } from '@/features/session/presentation/components/VendorTopBar';
import { useVendorSession } from '@/features/session/presentation/useVendorSession';
import { useI18n } from '@/i18n';

export default function HistoryPage() {
  const { t } = useI18n();
  const session = useVendorSession();
  const history = useOrderHistory(session.vendor?.branchId ?? '');

  return (
    <AppShell activeKey="history" onSignOut={session.signOut}>
      <VendorTopBar
        title={t('history.title')}
        session={session}
        onToggleSound={() => session.toggleSound(() => undefined)}
      />
      <HistoryView state={history} />
    </AppShell>
  );
}
