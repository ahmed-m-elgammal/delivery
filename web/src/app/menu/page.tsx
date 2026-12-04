'use client';

// Menu screen: every item on the branch menu, with the one switch a vendor
// needs mid-shift, plus search and the paged list.
import { AppShell } from '@/components/ui/AppShell';
import { MenuView } from '@/features/menu/presentation/components/MenuView';
import { useMenu } from '@/features/menu/presentation/useMenu';
import { VendorTopBar } from '@/features/session/presentation/components/VendorTopBar';
import { useVendorSession } from '@/features/session/presentation/useVendorSession';
import { useI18n } from '@/i18n';

export default function MenuPage() {
  const { t } = useI18n();
  const session = useVendorSession();
  const menu = useMenu(session.vendor?.id ?? null);

  return (
    <AppShell activeKey="menu" onSignOut={session.signOut} fixture>
      <VendorTopBar
        title={t('menu.title')}
        session={session}
        onToggleSound={() => session.toggleSound(() => undefined)}
      />
      <MenuView state={menu} />
    </AppShell>
  );
}
