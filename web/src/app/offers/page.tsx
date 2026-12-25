'use client';

// Offers screen: the shop's own claims and where each one stands. A submit goes
// to an admin for review; nothing here puts a claim in front of a customer.
import { AppShell } from '@/components/ui/AppShell';
import { VendorOffersView } from '@/features/vendor-offers/presentation/components/VendorOffersView';
import { useVendorOffers } from '@/features/vendor-offers/presentation/useVendorOffers';
import { VendorTopBar } from '@/features/session/presentation/components/VendorTopBar';
import { useVendorSession } from '@/features/session/presentation/useVendorSession';
import { useI18n } from '@/i18n';

export default function OffersPage() {
  const { t } = useI18n();
  const session = useVendorSession();
  const offers = useVendorOffers(session.vendor?.id ?? '');

  return (
    <AppShell activeKey="offers" onSignOut={session.signOut}>
      <VendorTopBar
        title={t('offers.title')}
        session={session}
        onToggleSound={() => session.toggleSound(() => undefined)}
      />
      <VendorOffersView state={offers} />
    </AppShell>
  );
}
