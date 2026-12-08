'use client';

// Promos screen: the codes the branch runs, how much each takes off, and the
// switch that asks Marketak to put one live or takes it off again.
import { AppShell } from '@/components/ui/AppShell';
import { PromosView } from '@/features/promos/presentation/components/PromosView';
import { usePromos } from '@/features/promos/presentation/usePromos';
import { VendorTopBar } from '@/features/session/presentation/components/VendorTopBar';
import { useVendorSession } from '@/features/session/presentation/useVendorSession';
import { useI18n } from '@/i18n';

export default function PromosPage() {
  const { t } = useI18n();
  const session = useVendorSession();
  const promos = usePromos(session.vendor?.branchId ?? '');

  return (
    <AppShell activeKey="promos" onSignOut={session.signOut}>
      <VendorTopBar
        title={t('promo.title')}
        session={session}
        onToggleSound={() => session.toggleSound(() => undefined)}
      />
      <PromosView state={promos} />
    </AppShell>
  );
}
