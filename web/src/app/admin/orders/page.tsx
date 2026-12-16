'use client';

// Admin orders list (tasks.md 3.2, read-only history slice).
import { AdminShell } from '@/components/ui/AdminShell';
import { AdminTopBar } from '@/features/admin-shell/presentation/components/AdminTopBar';
import { useAdminSession } from '@/features/admin-shell/presentation/useAdminSession';
import { OrdersListView } from '@/features/admin-orders/presentation/components/OrdersListView';
import { useAdminOrders } from '@/features/admin-orders/presentation/useAdminOrders';
import { useI18n } from '@/i18n';

export default function AdminOrdersPage() {
  const { t } = useI18n();
  const session = useAdminSession();
  const state = useAdminOrders();

  return (
    <AdminShell activeKey="orders" onSignOut={session.signOut}>
      <AdminTopBar
        title={t('admin.orders.title')}
        subtitle={t('admin.orders.subtitle')}
        session={session}
      />
      <OrdersListView state={state} />
    </AdminShell>
  );
}
