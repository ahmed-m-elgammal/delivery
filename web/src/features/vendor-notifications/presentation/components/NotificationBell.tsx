'use client';

import { useEffect, useState } from 'react';
import { Sheet } from '@/components/ui/Sheet';
import { IconButton } from '@/components/ui/IconButton';
import { IconBell } from '@/components/ui/icons';
import { useI18n } from '@/i18n';
import { formatCount, formatPlural } from '@/lib/format';
import type { VendorNotificationsState } from '../useVendorNotifications';
import { NotificationList } from './NotificationList';
import styles from './notifications.module.css';

/**
 * The shop's bell. The count is the server's unread count, so it survives a
 * refresh, a second tablet and a tab that was closed while orders arrived.
 *
 * Opening the list is what marks the rows seen: they stay in the list, drawn as
 * read, so the shop can still see what came in while nobody was at the screen.
 */
export function NotificationBell({ state }: { state: VendorNotificationsState }) {
  const { t, locale } = useI18n();
  const [open, setOpen] = useState(false);
  const { feed, unseen, markSeen } = state;
  // the ids, not the array: the array is rebuilt on every render
  const unseenKey = unseen.join(',');

  useEffect(() => {
    if (!open || unseenKey === '') return;
    markSeen(unseenKey.split(','));
  }, [open, unseenKey, markSeen]);

  const count = formatCount(feed.unread, locale);
  // the count in front of a word needs its Arabic family, not a bare number
  const label =
    feed.unread > 0
      ? formatPlural(feed.unread, locale, t, {
          one: 'notif.bellUnread.one',
          two: 'notif.bellUnread.two',
          few: 'notif.bellUnread.few',
          many: 'notif.bellUnread.many',
        })
      : t('notif.bell');

  return (
    <>
      <IconButton
        className={styles.bell}
        aria-haspopup="dialog"
        aria-expanded={open}
        aria-label={label}
        title={label}
        onClick={() => setOpen((value) => !value)}
      >
        <IconBell size="sm" />
        {feed.unread > 0 ? (
          <span className={styles.badge} aria-hidden="true">
            {count}
          </span>
        ) : null}
      </IconButton>
      {open ? (
        <Sheet title={t('notif.title')} description={t('notif.lead')} onClose={() => setOpen(false)}>
          <NotificationList items={feed.items} />
        </Sheet>
      ) : null}
    </>
  );
}
