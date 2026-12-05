'use client';

// Vendor area root: the live incoming-orders board (tasks.md 4.2).
import { AppShell } from '@/components/ui/AppShell';
import { useBranchStatus } from '@/features/hours/presentation/BranchStatusProvider';
import { useOrderRing } from '@/features/orders/presentation/useOrderRing';
import { useOrdersBoard } from '@/features/orders/presentation/useOrdersBoard';
import { OrdersBoardView } from '@/features/orders/presentation/components/OrdersBoardView';
import { VendorTopBar } from '@/features/session/presentation/components/VendorTopBar';
import { useVendorSession } from '@/features/session/presentation/useVendorSession';
import { useVendorSettings } from '@/features/settings/presentation/useVendorSettings';
import { useWakeLock } from '@/features/pwa/presentation/useWakeLock';
import { useI18n } from '@/i18n';

export default function LiveOrdersPage() {
  const { t } = useI18n();
  const session = useVendorSession();
  const branch = useBranchStatus();
  const state = useOrdersBoard({
    vendorId: session.vendor?.id ?? '',
    branchId: session.vendor?.branchId ?? '',
    paused: !branch.takingOrders,
  });
  // The tablet stays awake while this screen is open, so no order is missed asleep.
  useWakeLock(true);
  // The alert window comes from the settings table (rule 5), not from a constant.
  const settings = useVendorSettings();
  // The ring sounds like a phone and runs for the window the vendor has to
  // accept, then stops. It only fires for an order that arrives while the
  // board is open, and it stops the moment that order is accepted.
  const ring = useOrderRing({
    waitingIds: state.board ? state.unaccepted.map((order) => order.partId) : null,
    enabled: session.soundEnabled,
    stretchMs: settings.vendorAlertMinutes * 60_000,
  });

  return (
    <AppShell activeKey="orders" onSignOut={session.signOut}>
      <VendorTopBar
        title={t('board.title')}
        session={session}
        onToggleSound={() => session.toggleSound(ring.unlock)}
      />
      <OrdersBoardView
        state={state}
        urgentSeconds={settings.vendorAlertUrgentSeconds}
        prepDefaultMinutes={settings.defaultPrepMinutes}
        ring={ring}
      />
    </AppShell>
  );
}
