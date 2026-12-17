// Seam for the admin live board. Supabase version (docs/dashboard-realtime.md):
// one select of open orders with card columns only, then one Realtime channel
// on orders for changes. The screen's clock only ticks the elapsed minutes it
// already has; the only timer is the repository's own slow re-read of the
// snapshot while the tab is visible, which bounds a feed that stays subscribed
// and stops delivering. A re-read that fails reports the board offline.
import type { BoardHandlers } from './board';

export interface AdminBoardRepository {
  /** Opens the snapshot and the change stream; the returned function closes it. */
  subscribe(handlers: BoardHandlers): () => void;
}
