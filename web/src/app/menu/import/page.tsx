'use client';

// Menu import: paste or upload a spreadsheet, check it, confirm. Nothing is
// written until the vendor confirms.
import { AppShell } from '@/components/ui/AppShell';
import { ImportView } from '@/features/menu-import/presentation/components/ImportView';
import { useMenuImport } from '@/features/menu-import/presentation/useMenuImport';
import { VendorTopBar } from '@/features/session/presentation/components/VendorTopBar';
import { useVendorSession } from '@/features/session/presentation/useVendorSession';
import { useI18n } from '@/i18n';

export default function MenuImportPage() {
  const { t } = useI18n();
  const session = useVendorSession();
  const menuImport = useMenuImport();

  return (
    <AppShell activeKey="menu" onSignOut={session.signOut}>
      <VendorTopBar
        title={t('import.title')}
        session={session}
        onToggleSound={() => session.toggleSound(() => undefined)}
      />
      <ImportView state={menuImport} />
    </AppShell>
  );
}
