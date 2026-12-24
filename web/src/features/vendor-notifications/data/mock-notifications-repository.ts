import { EMPTY_FEED, type NotificationFeed } from '../domain/notification';
import type { NotificationsRepository } from '../domain/notifications-repository';

/**
 * The demo build's feed. The vendor screens in a demo run on fixtures and there
 * is no signed-in person for the server to write rows for, so the bell is drawn
 * with nothing in it rather than with invented orders.
 */
export class MockNotificationsRepository implements NotificationsRepository {
  async load(): Promise<NotificationFeed> {
    return EMPTY_FEED;
  }

  subscribe(): () => void {
    return () => {};
  }

  async markSeen(): Promise<number> {
    return 0;
  }
}
