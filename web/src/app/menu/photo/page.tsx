'use client';

// Menu photo import: photograph a printed menu, fix the draft, confirm. The
// items wait for admin approval before they reach the live menu.
import { AppShell } from '@/components/ui/AppShell';
import { PhotoImportView } from '@/features/menu-photo-import/presentation/components/PhotoImportView';
import { usePhotoImport } from '@/features/menu-photo-import/presentation/usePhotoImport';
import { VendorTopBar } from '@/features/session/presentation/components/VendorTopBar';
import { useVendorSession } from '@/features/session/presentation/useVendorSession';
import { useI18n } from '@/i18n';

export default function MenuPhotoImportPage() {
  const { t } = useI18n();
  const session = useVendorSession();
  const photoImport = usePhotoImport();

  return (
    <AppShell activeKey="menu" onSignOut={session.signOut}>
      <VendorTopBar
        title={t('photo.title')}
        session={session}
        onToggleSound={() => session.toggleSound(() => undefined)}
      />
      <PhotoImportView state={photoImport} />
    </AppShell>
  );
}
