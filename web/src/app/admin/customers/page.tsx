'use client';

// Admin customers: order counts and refusal flags per customer, in one table.
import { AdminShell } from '@/components/ui/AdminShell';
import { AdminTopBar } from '@/features/admin-shell/presentation/components/AdminTopBar';
import { useAdminSession } from '@/features/admin-shell/presentation/useAdminSession';
import { CustomersView } from '@/features/admin-customers/presentation/components/CustomersView';
import { useAdminCustomers } from '@/features/admin-customers/presentation/useAdminCustomers';
import { useI18n } from '@/i18n';

export default function AdminCustomersPage() {
  const { t } = useI18n();
  const session = useAdminSession();
  const state = useAdminCustomers();

  return (
    <AdminShell activeKey="customers" onSignOut={session.signOut}>
      <AdminTopBar
        title={t('admin.customers.title')}
        subtitle={t('admin.customers.subtitle')}
        session={session}
      />
      <CustomersView state={state} />
    </AdminShell>
  );
}
