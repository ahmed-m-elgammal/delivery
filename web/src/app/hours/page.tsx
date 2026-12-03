'use client';

// Hours and busy screen: when the branch takes orders, and the pause switch
// that stops new ones without touching the orders already on the board.
import { AppShell } from '@/components/ui/AppShell';
import { HoursView } from '@/features/hours/presentation/components/HoursView';
import { useHours } from '@/features/hours/presentation/useHours';
import { VendorTopBar } from '@/features/session/presentation/components/VendorTopBar';
import { useVendorSession } from '@/features/session/presentation/useVendorSession';
import { useI18n } from '@/i18n';

export default function HoursPage() {
  const { t } = useI18n();
  const session = useVendorSession();
  const hours = useHours();

  return (
    <AppShell activeKey="hours" onSignOut={session.signOut}>
      <VendorTopBar
        title={t('hours.title')}
        session={session}
        onToggleSound={() => session.toggleSound(() => undefined)}
      />
      <HoursView state={hours} />
    </AppShell>
  );
}
