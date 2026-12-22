// The seam between the vendor's notification bell and the backend, the same
// shape as the orders repository: the screens and hooks depend on this
// interface, so the demo build and a test can stand in for Supabase.
//
// Supabase implementation (docs/dashboard-realtime.md):
// - load: one rpc on vendor_notifications (0280) for the branch being shown.
// - subscribe: one Realtime channel on `notifications`, filtered to this
//   person's own rows. RLS (notifications_own) already limits what can arrive;
//   the filter only keeps other people's changes off the wire.
// - markSeen: one rpc on mark_vendor_notifications_read (0280), and only on
//   the caller's own rows.
import type { NotificationFeed } from './notification';

export interface NotificationsRealtimeHandlers {
  onFeed: (feed: NotificationFeed) => void;
  /** A row just arrived. The page rings on this, not on a poll. */
  onArrival: (id: string) => void;
  onConnectionChange: (state: 'live' | 'reconnecting') => void;
}

export interface NotificationsRepository {
  /** The branch's feed: unread count and the newest rows, seen or not. */
  load(branchId: string): Promise<NotificationFeed>;
  /** Opens the live stream. Returns the unsubscribe function. */
  subscribe(branchId: string, handlers: NotificationsRealtimeHandlers): () => void;
  /** Marks rows seen. Returns how many were actually still unseen. */
  markSeen(ids: string[]): Promise<number>;
}
