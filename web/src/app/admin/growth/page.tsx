'use client';

// Admin growth: promo effect, vendor margin, customer trend.
import { AdminShell } from '@/components/ui/AdminShell';
import { AdminTopBar } from '@/features/admin-shell/presentation/components/AdminTopBar';
import { useAdminSession } from '@/features/admin-shell/presentation/useAdminSession';
import { GrowthView } from '@/features/admin-growth/presentation/components/GrowthView';
import { useAdminGrowth } from '@/features/admin-growth/presentation/useAdminGrowth';
import { useI18n } from '@/i18n';

export default function AdminGrowthPage() {
  const { t } = useI18n();
  const session = useAdminSession();
  const state = useAdminGrowth();

  return (
    <AdminShell activeKey="growth" onSignOut={session.signOut}>
      <AdminTopBar title={t('admin.growth.title')}
        subtitle={t('admin.growth.subtitle')} session={session} />
      <GrowthView state={state} />
    </AdminShell>
  );
}
