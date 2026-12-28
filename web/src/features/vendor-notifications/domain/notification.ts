// One notification as the vendor's dashboard reads it: an order that came in.
//
// The row itself lives in `notifications` (0011), the same table the customer's
// status pushes use, written for this vendor's staff by 0280. Nothing here is
// invented for the dashboard: `read_at` is the same column, and the badge is a
// count of the rows whose `read_at` is still empty, so a refresh cannot lose it.
//
// Deliberately small (docs/dashboard-realtime.md rule 3): the order code, how
// many items, when it came in, whether this person has seen it, and the step
// the part is on now. No customer, no lines, no money.

/** The step the part is on now, which is what tells a reader whether it still needs him. */
export type NoticeState = 'waiting' | 'taken' | 'done';

export interface VendorNotification {
  id: string;
  /** The part this is about; null only if the row outlives its part. */
  partId: string | null;
  /** The code the shop reads out to support, e.g. "MK-000123" (0134). */
  orderCode: string;
  itemCount: number;
  createdAt: string;
  /** Null while this person has not seen it. */
  readAt: string | null;
  /** The part's step code right now, e.g. 'placed', 'preparing'. */
  partStatus: string | null;
}

export interface NotificationFeed {
  /** Rows this person has not seen yet. The badge, and nothing else, is this number. */
  unread: number;
  items: VendorNotification[];
}

export const EMPTY_FEED: NotificationFeed = { unread: 0, items: [] };

const text = (value: unknown): string => (typeof value === 'string' ? value : '');

/** Defensive read of the `vendor_notifications` payload (0280). */
export function parseFeed(raw: unknown): NotificationFeed {
  const payload = (raw ?? {}) as { unread?: unknown; items?: unknown };
  const items = Array.isArray(payload.items) ? payload.items : [];
  const parsed: VendorNotification[] = [];
  for (const entry of items) {
    const row = (entry ?? {}) as Record<string, unknown>;
    const id = text(row.id);
    if (!id) continue;
    parsed.push({
      id,
      partId: text(row.part_id) || null,
      orderCode: text(row.order_code),
      itemCount: Number(row.item_count ?? 0) || 0,
      createdAt: text(row.created_at),
      readAt: text(row.read_at) || null,
      partStatus: text(row.part_status) || null,
    });
  }
  const unread = Number(payload.unread ?? 0);
  return { unread: Number.isFinite(unread) ? unread : 0, items: parsed };
}

/**
 * Whether the order behind a row still needs the shop.
 *
 * This is the half that keeps the list honest: an old row is a record of an
 * order that came in, not a claim that it is still sitting there. A part the
 * shop accepted reads as taken, a part that is gone reads as finished, and only
 * one still at 'placed' reads as waiting.
 */
export function noticeState(item: VendorNotification): NoticeState {
  switch (item.partStatus) {
    case 'placed':
      return 'waiting';
    case 'accepted':
    case 'preparing':
    case 'ready':
    case 'ready_for_pickup':
      return 'taken';
    default:
      return 'done';
  }
}

/** The dictionary key for a row's state, so the copy stays in both languages. */
export function noticeStateKey(item: VendorNotification): string {
  switch (noticeState(item)) {
    case 'waiting':
      return 'notif.stateWaiting';
    case 'taken':
      return 'notif.stateTaken';
    default:
      return 'notif.stateDone';
  }
}

/** The rows this person has not seen, which is what opening the list marks. */
export function unseenIds(feed: NotificationFeed): string[] {
  return feed.items.filter((item) => item.readAt === null).map((item) => item.id);
}

/** The feed after those rows are marked seen, so the badge clears without a re-read. */
export function markSeen(feed: NotificationFeed, ids: string[], at: string): NotificationFeed {
  if (ids.length === 0) return feed;
  const seen = new Set(ids);
  const items = feed.items.map((item) =>
    seen.has(item.id) && item.readAt === null ? { ...item, readAt: at } : item,
  );
  return { unread: items.filter((item) => item.readAt === null).length, items };
}
