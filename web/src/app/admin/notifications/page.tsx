'use client';

// Admin announcements: one push to every phone, in Arabic and English, each
// phone reading its own. No separate notification channel: an announcement
// lands in the same channel as the order pushes and is muted with them.
import { AdminShell } from '@/components/ui/AdminShell';
import { Button } from '@/components/ui/Button';
import { AdminTopBar } from '@/features/admin-shell/presentation/components/AdminTopBar';
import { useAdminSession } from '@/features/admin-shell/presentation/useAdminSession';
import { announcementsRepository } from '@/features/admin-notifications/data';
import { NotificationsView } from '@/features/admin-notifications/presentation/components/NotificationsView';
import { useAnnouncements } from '@/features/admin-notifications/presentation/useAnnouncements';
import { useI18n } from '@/i18n';

export default function AdminNotificationsPage() {
  const { t } = useI18n();
  const session = useAdminSession();
  const state = useAnnouncements(announcementsRepository);

  return (
    <AdminShell activeKey="notifications" onSignOut={session.signOut}>
      <AdminTopBar
        title={t('adminNotifications.title')}
        subtitle={t('adminNotifications.subtitle')}
        session={session}
        actions={
          <Button variant="secondary" onClick={state.reload}>
            {t('common.refresh')}
          </Button>
        }
      />
      <NotificationsView state={state} />
    </AdminShell>
  );
}
