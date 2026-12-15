// Seam for the admins screen. The Supabase version reads admin_admins_list()
// (0192) and calls the invite-admin edge function; both answer an admin only.
import type { AdminRow, InviteOutcome } from './admins';

export interface AdminAdminsRepository {
  list(): Promise<AdminRow[]>;
  /**
   * One step without `confirmUserId`: a new address is invited and granted, and
   * an address that already has a login comes back as the question to ask.
   * With it: that account is granted, because the admin has seen whose it is.
   */
  invite(email: string, confirmUserId?: string): Promise<InviteOutcome>;
}
