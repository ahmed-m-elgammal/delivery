'use client';

// Screenshot harness for the composer, not part of the console: the real
// screen with a stub data source so it can be rendered without a backend.
import { AdminShell } from '@/components/ui/AdminShell';
import { AdminTopBar } from '@/features/admin-shell/presentation/components/AdminTopBar';
import { useAdminSession } from '@/features/admin-shell/presentation/useAdminSession';
import type { AnnouncementsRepository } from '@/features/admin-notifications/data/announcements-repository';
import { NotificationsView } from '@/features/admin-notifications/presentation/components/NotificationsView';
import { useAnnouncements } from '@/features/admin-notifications/presentation/useAnnouncements';
import { useI18n } from '@/i18n';

const stub: AnnouncementsRepository = {
  reach: async () => ({ devices: 1284, ar: 986, en: 298 }),
  send: async () => ({ needsConfirmation: true, reach: 1284, threshold: 200 }),
  cancel: async () => ({ canceled: true }),
  sent: async () => [
    {
      id: '1',
      titleAr: 'إغلاق الليلة',
      titleEn: 'Closed tonight',
      bodyAr: 'نغلق الساعة العاشرة، كل الطلبات اللي قبل كده زي ما هي',
      bodyEn: 'We close at ten, every order before that stands',
      imageUrl: null,
      targetCount: 1201,
      scheduledFor: '2026-12-25T22:00:00Z',
      createdAt: '2026-12-25T12:00:00Z',
      canceledAt: null,
      createdBy: 'Ali',
      state: 'sent',
      sentCount: 1174,
      droppedCount: 27,
      failedCount: 0,
      note: null,
    },
    {
      id: '2',
      titleAr: 'منيو جديد',
      titleEn: 'New menu',
      bodyAr: 'المنيو الجديد نزل',
      bodyEn: 'The new menu is live',
      imageUrl: null,
      targetCount: 1180,
      scheduledFor: '2026-12-24T18:00:00Z',
      createdAt: '2026-12-24T17:00:00Z',
      canceledAt: '2026-12-24T17:30:00Z',
      createdBy: 'Ali',
      state: 'skipped',
      sentCount: 0,
      droppedCount: 0,
      failedCount: 0,
      note: 'canceled',
    },
  ],
};

export default function Preview() {
  const { t } = useI18n();
  const session = useAdminSession();
  const state = useAnnouncements(stub);

  return (
    <AdminShell activeKey="notifications" onSignOut={session.signOut}>
      <AdminTopBar
        title={t('adminNotifications.title')}
        subtitle={t('adminNotifications.subtitle')}
        session={session}
      />
      <NotificationsView
        state={state}
        initialDraft={{
          titleAr: 'إغلاق الليلة',
          titleEn: 'Closed tonight',
          bodyAr: 'نغلق الساعة العاشرة، كل الطلبات اللي قبل كده زي ما هي',
          bodyEn: 'We close at ten, every order before that stands',
          imageUrl: 'https://cdn.marketak.app/announcements/tonight.jpg',
        }}
      />
    </AdminShell>
  );
}
