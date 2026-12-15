'use client';

// Admin offers popup: write, edit, schedule and turn off the announcement the
// customer app shows on home.
import { AdminShell } from '@/components/ui/AdminShell';
import { Button } from '@/components/ui/Button';
import { AdminTopBar } from '@/features/admin-shell/presentation/components/AdminTopBar';
import { useAdminSession } from '@/features/admin-shell/presentation/useAdminSession';
import { OffersView } from '@/features/admin-offers/presentation/components/OffersView';
import { useAdminOffers } from '@/features/admin-offers/presentation/useAdminOffers';
import { useI18n } from '@/i18n';

export default function AdminOffersPage() {
  const { t } = useI18n();
  const session = useAdminSession();
  const state = useAdminOffers();

  return (
    <AdminShell activeKey="offers" onSignOut={session.signOut}>
      <AdminTopBar
        title={t('offers.title')}
        subtitle={t('offers.subtitle')}
        session={session}
        actions={
          <Button variant="secondary" onClick={state.reload}>
            {t('common.refresh')}
          </Button>
        }
      />
      <OffersView state={state} />
    </AdminShell>
  );
}
