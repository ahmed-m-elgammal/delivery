'use client';

// Payouts screen: what Marketak still owes the branch, how the number is built,
// and the statement behind it.
import { AppShell } from '@/components/ui/AppShell';
import { PayoutsView } from '@/features/payouts/presentation/components/PayoutsView';
import { usePayouts } from '@/features/payouts/presentation/usePayouts';
import { VendorTopBar } from '@/features/session/presentation/components/VendorTopBar';
import { useVendorSession } from '@/features/session/presentation/useVendorSession';
import { useI18n } from '@/i18n';

export default function PayoutsPage() {
  const { t } = useI18n();
  const session = useVendorSession();
  const payouts = usePayouts();

  return (
    <AppShell activeKey="payouts" onSignOut={session.signOut} fixture>
      <VendorTopBar
        title={t('payouts.title')}
        session={session}
        onToggleSound={() => session.toggleSound(() => undefined)}
      />
      <PayoutsView state={payouts} />
    </AppShell>
  );
}
