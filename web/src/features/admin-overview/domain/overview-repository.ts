// The seam between the overview screen and its data. The Supabase version is
// one read of per-day aggregates; the screen never sees order rows.
import type { AdminOverview } from './overview';

export interface AdminOverviewRepository {
  load(): Promise<AdminOverview>;
}
