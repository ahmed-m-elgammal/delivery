'use client';

// Branding screen: the vendor's logo and cover, the two pictures customers see
// on the home cards and the vendor page.
import { AppShell } from '@/components/ui/AppShell';
import { BrandingView } from '@/features/branding/presentation/components/BrandingView';
import { useBranding } from '@/features/branding/presentation/useBranding';
import { VendorTopBar } from '@/features/session/presentation/components/VendorTopBar';
import { useVendorSession } from '@/features/session/presentation/useVendorSession';
import { useI18n } from '@/i18n';

export default function BrandingPage() {
  const { t } = useI18n();
  const session = useVendorSession();
  const branding = useBranding(session.vendor?.id ?? '');

  return (
    <AppShell activeKey="branding" onSignOut={session.signOut}>
      <VendorTopBar
        title={t('branding.title')}
        session={session}
        onToggleSound={() => session.toggleSound(() => undefined)}
      />
      <BrandingView state={branding} />
    </AppShell>
  );
}
