'use client';

// Vendor area root: the live incoming-orders board (tasks.md 4.2).
import { AppShell } from '@/components/ui/AppShell';
import { useBranchStatus } from '@/features/hours/presentation/BranchStatusProvider';
import { useAlertChime } from '@/features/orders/presentation/useAlertChime';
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
  const chime = useAlertChime({
    active: state.unaccepted.length > 0,
    enabled: session.soundEnabled,
    repeatMs: settings.vendorAlertRepeatMinutes * 60_000,
  });

  return (
    <AppShell activeKey="orders" onSignOut={session.signOut}>
      <VendorTopBar
        title={t('board.title')}
        session={session}
        onToggleSound={() => session.toggleSound(chime.unlock)}
      />
      <OrdersBoardView
        state={state}
        urgentSeconds={settings.vendorAlertUrgentSeconds}
        prepDefaultMinutes={settings.defaultPrepMinutes}
      />
    </AppShell>
  );
}
