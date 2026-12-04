'use client';

// Vendor area root: the live incoming-orders board (tasks.md 4.2).
import { AppShell } from '@/components/ui/AppShell';
import { useBranchStatus } from '@/features/hours/presentation/BranchStatusProvider';
import { useAlertChime } from '@/features/orders/presentation/useAlertChime';
import { useNow } from '@/features/orders/presentation/useNow';
import { useOrdersBoard } from '@/features/orders/presentation/useOrdersBoard';
import { OrdersBoardView } from '@/features/orders/presentation/components/OrdersBoardView';
import { VendorTopBar } from '@/features/session/presentation/components/VendorTopBar';
import { useVendorSession } from '@/features/session/presentation/useVendorSession';
import { vendorSettings } from '@/features/settings/domain/vendor-settings';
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
  const now = useNow();
  const chime = useAlertChime({
    active: state.unaccepted.length > 0,
    enabled: session.soundEnabled,
    repeatMs: vendorSettings.vendorAlertRepeatMinutes * 60_000,
  });

  return (
    <AppShell activeKey="orders" onSignOut={session.signOut} fixture>
      <VendorTopBar
        title={t('board.title')}
        session={session}
        onToggleSound={() => session.toggleSound(chime.unlock)}
      />
      <OrdersBoardView state={state} now={now} />
    </AppShell>
  );
}
