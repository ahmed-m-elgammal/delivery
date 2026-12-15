// Seam for the admins screen. The Supabase version reads admin_admins_list()
// (0192) and calls the invite-admin edge function; both answer an admin only.
import type { AdminRow } from './admins';

/** What the screen says after a successful invite. */
export interface InviteResult {
  email: string;
  /** False when the address already had a login, so no email was sent. */
  invited: boolean;
}

export interface AdminAdminsRepository {
  list(): Promise<AdminRow[]>;
  invite(email: string): Promise<InviteResult>;
}
