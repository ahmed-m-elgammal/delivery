import type { SupabaseClient } from '@supabase/supabase-js';
import { parseFeed, type NotificationFeed } from '../domain/notification';
import type {
  NotificationsRealtimeHandlers,
  NotificationsRepository,
} from '../domain/notifications-repository';

/**
 * The feed that still has to be re-read while the socket looks healthy.
 *
 * 17 Dec, on the test project: the channel reported SUBSCRIBED and then
 * delivered nothing. The board carries the same net for the same reason (see
 * supabase-orders-repository). Without it a quiet feed would look like a quiet
 * shop, which is the one thing this feature exists to prevent.
 */
const SILENT_FEED_RECHECK_MS = 60_000;

const visible = () => typeof document === 'undefined' || document.visibilityState === 'visible';

export class NotificationsError extends Error {
  /** The server code after 'vendor_order:', or 'unknown'. */
  readonly code: string;
  constructor(code: string) {
    super(code);
    this.code = code;
  }
}

function failure(message: string): NotificationsError {
  const match = /^vendor_order:(\w+)/.exec(message);
  return new NotificationsError(match ? match[1] : 'unknown');
}

export function createSupabaseNotificationsRepository(
  client: SupabaseClient,
): NotificationsRepository {
  async function load(branchId: string): Promise<NotificationFeed> {
    const { data, error } = await client.rpc('vendor_notifications', { p_branch_id: branchId });
    if (error) throw failure(error.message);
    return parseFeed(data);
  }

  return {
    load,

    subscribe(branchId: string, handlers: NotificationsRealtimeHandlers): () => void {
      let closed = false;
      let channel: ReturnType<SupabaseClient['channel']> | null = null;

      const reread = async (arrivedId?: string) => {
        let feed: NotificationFeed;
        try {
          feed = await load(branchId);
        } catch {
          if (!closed) handlers.onConnectionChange('reconnecting');
          return;
        }
        if (closed) return;
        handlers.onFeed(feed);
        // Ring only for a row this branch's list actually holds: a person who
        // works at two stores is told about the store they are looking at, and
        // the bell and the board never disagree about what just arrived.
        if (arrivedId && feed.items.some((item) => item.id === arrivedId)) {
          handlers.onArrival(arrivedId);
        }
      };

      // Paint from a read straight away rather than waiting for the socket to
      // settle: a shop opening the dashboard must see what it missed at once.
      void reread();

      void client.auth.getSession().then(({ data }) => {
        const uid = data.session?.user.id;
        if (closed) return;
        if (!uid) {
          handlers.onConnectionChange('reconnecting');
          return;
        }
        channel = client
          .channel(`vendor-notifications:${uid}`)
          .on(
            'postgres_changes',
            {
              event: 'INSERT',
              schema: 'public',
              table: 'notifications',
              filter: `user_id=eq.${uid}`,
            },
            (payload) => {
              if (closed) return;
              const id = (payload.new as { id?: string }).id;
              void reread(id);
            },
          )
          .subscribe((status) => {
            if (closed) return;
            if (status === 'SUBSCRIBED') {
              handlers.onConnectionChange('live');
              // one read per (re)connect, so anything written while the socket
              // was down is not lost; this is not a poll
              void reread();
            } else {
              handlers.onConnectionChange('reconnecting');
            }
          });
      });

      // A row that arrives while the tab is in the background is still an order
      // waiting, so the badge is re-read when the tab comes back.
      const onVisible = () => {
        if (closed || !visible()) return;
        void reread();
      };
      document.addEventListener('visibilitychange', onVisible);

      const safetyNet = setInterval(() => {
        if (closed || !visible()) return;
        void reread();
      }, SILENT_FEED_RECHECK_MS);

      return () => {
        closed = true;
        clearInterval(safetyNet);
        document.removeEventListener('visibilitychange', onVisible);
        if (channel) void client.removeChannel(channel);
      };
    },

    async markSeen(ids: string[]): Promise<number> {
      if (ids.length === 0) return 0;
      const { data, error } = await client.rpc('mark_vendor_notifications_read', { p_ids: ids });
      if (error) throw failure(error.message);
      return Number(data ?? 0) || 0;
    },
  };
}
