'use client';

// Admin promos: platform promo codes on real data. Cash only, live at once,
// "off" keeps the code as a draft. No demo pill: nothing here is a fixture.
import { AdminShell } from '@/components/ui/AdminShell';
import { AdminTopBar } from '@/features/admin-shell/presentation/components/AdminTopBar';
import { useAdminSession } from '@/features/admin-shell/presentation/useAdminSession';
import { PromosView } from '@/features/admin-promos/presentation/components/PromosView';
import { useAdminPromos } from '@/features/admin-promos/presentation/useAdminPromos';
import { useI18n } from '@/i18n';

export default function AdminPromosPage() {
  const { t } = useI18n();
  const session = useAdminSession();
  const state = useAdminPromos();

  return (
    <AdminShell activeKey="promos" onSignOut={session.signOut}>
      <AdminTopBar title={t('adminPromos.title')} session={session} />
      <PromosView state={state} />
    </AdminShell>
  );
}
