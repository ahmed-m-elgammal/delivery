// Seam for the admin live board. Supabase version (docs/dashboard-realtime.md):
// one select of open orders with card columns only, then one Realtime channel
// on orders for changes. No setInterval fetch anywhere; the screen's clock only
// ticks the elapsed minutes it already has.
import type { BoardHandlers } from './board';

export interface AdminBoardRepository {
  /** Opens the snapshot and the change stream; the returned function closes it. */
  subscribe(handlers: BoardHandlers): () => void;
}
