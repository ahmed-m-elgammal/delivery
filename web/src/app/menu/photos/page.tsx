'use client';

// Bulk photo attach: the shop's own pictures, matched to the shop's own items by
// a map file. Nothing is written until the vendor confirms, and the only write is
// the item's picture key (0195), which is live at once because a picture is not a
// price.
import { AppShell } from '@/components/ui/AppShell';
import { PhotoAttachView } from '@/features/menu-photo-attach/presentation/components/PhotoAttachView';
import { usePhotoAttach } from '@/features/menu-photo-attach/presentation/usePhotoAttach';
import { VendorTopBar } from '@/features/session/presentation/components/VendorTopBar';
import { useVendorSession } from '@/features/session/presentation/useVendorSession';
import { useI18n } from '@/i18n';

export default function MenuPhotosPage() {
  const { t } = useI18n();
  const session = useVendorSession();
  const attach = usePhotoAttach();

  return (
    <AppShell activeKey="menu" onSignOut={session.signOut}>
      <VendorTopBar
        title={t('attach.title')}
        session={session}
        onToggleSound={() => session.toggleSound(() => undefined)}
      />
      <PhotoAttachView state={attach} />
    </AppShell>
  );
}
