import type { SupabaseClient } from '@supabase/supabase-js';
import type { AdminAdminsRepository } from '../domain/admins-repository.ts';
import { AdminsError, adminsFailureFor, inviteFailureFrom, parseAdminRow } from '../domain/admins.ts';

interface RowWire {
  user_id?: unknown;
  email?: unknown;
  display_name?: unknown;
  status?: unknown;
  requested_at?: unknown;
  decided_at?: unknown;
}

/** The edge function's body, on the way back. */
interface InviteWire {
  email?: unknown;
  invited?: unknown;
}

/**
 * The invite's failure as the screen words it. supabase-js hands the answer back
 * as a Response on `context`; a request that never reached the function has no
 * response at all, and that is the plain failure.
 */
async function inviteFailure(error: unknown): Promise<AdminsError> {
  const response = (error as { context?: Response } | null)?.context;
  if (!response) return new AdminsError('failed');
  const body = (await response.json().catch(() => ({}))) as { error?: string };
  return new AdminsError(inviteFailureFrom(response.status, body));
}

/**
 * Runs on the signed-in admin's session: the list through admin_admins_list()
 * (a non-admin gets 42501), the invite through the edge function, which checks
 * the same role again before it creates anything.
 */
export function createSupabaseAdminsRepository(client: SupabaseClient): AdminAdminsRepository {
  return {
    async list() {
      const { data, error } = await client.rpc('admin_admins_list');
      if (error) throw new AdminsError(adminsFailureFor(error));
      return ((data ?? []) as RowWire[]).map(parseAdminRow);
    },
    async invite(email) {
      const { data, error } = await client.functions.invoke('invite-admin', {
        body: { email: email.trim() },
      });
      if (error) throw await inviteFailure(error);
      const answer = (data ?? {}) as InviteWire;
      return {
        email: typeof answer.email === 'string' ? answer.email : email.trim(),
        invited: answer.invited === true,
      };
    },
  };
}
