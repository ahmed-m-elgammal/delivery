'use client';

// Quick edit: every item in a grid, change a price by typing, mark an item out
// with one tap, save all changes at once.
import { AppShell } from '@/components/ui/AppShell';
import { QuickEditView } from '@/features/menu-quick-edit/presentation/components/QuickEditView';
import { useQuickEdit } from '@/features/menu-quick-edit/presentation/useQuickEdit';
import { VendorTopBar } from '@/features/session/presentation/components/VendorTopBar';
import { useVendorSession } from '@/features/session/presentation/useVendorSession';
import { useI18n } from '@/i18n';

export default function MenuQuickEditPage() {
  const { t } = useI18n();
  const session = useVendorSession();
  const quickEdit = useQuickEdit(session.vendor?.id ?? null);

  return (
    <AppShell activeKey="menu" onSignOut={session.signOut} fixture>
      <VendorTopBar
        title={t('quick.title')}
        session={session}
        onToggleSound={() => session.toggleSound(() => undefined)}
      />
      <QuickEditView state={quickEdit} />
    </AppShell>
  );
}
