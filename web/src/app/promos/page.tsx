'use client';

// Promos screen: the codes the branch runs, how much each takes off, and the
// switch that turns one on or off.
import { AppShell } from '@/components/ui/AppShell';
import { PromosView } from '@/features/promos/presentation/components/PromosView';
import { usePromos } from '@/features/promos/presentation/usePromos';
import { VendorTopBar } from '@/features/session/presentation/components/VendorTopBar';
import { useVendorSession } from '@/features/session/presentation/useVendorSession';
import { useI18n } from '@/i18n';

export default function PromosPage() {
  const { t } = useI18n();
  const session = useVendorSession();
  const promos = usePromos();

  return (
    <AppShell activeKey="promos" onSignOut={session.signOut} fixture>
      <VendorTopBar
        title={t('promo.title')}
        session={session}
        onToggleSound={() => session.toggleSound(() => undefined)}
      />
      <PromosView state={promos} />
    </AppShell>
  );
}
