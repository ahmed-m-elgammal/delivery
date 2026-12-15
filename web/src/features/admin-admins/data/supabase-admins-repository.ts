import type { SupabaseClient } from '@supabase/supabase-js';
import type { AdminAdminsRepository } from '../domain/admins-repository.ts';
import {
  AdminsError,
  adminsFailureFor,
  inviteFailureFrom,
  parseAdminRow,
  type InviteOutcome,
} from '../domain/admins.ts';

interface RowWire {
  user_id?: unknown;
  email?: unknown;
  display_name?: unknown;
  status?: unknown;
  requested_at?: unknown;
  decided_at?: unknown;
  last_sign_in_at?: unknown;
}

/** The edge function's body, either way. */
interface InviteWire {
  email?: unknown;
  invited?: unknown;
  already_admin?: unknown;
  user_id?: unknown;
  name?: unknown;
  created_at?: unknown;
  never_signed_in?: unknown;
  error?: unknown;
}

/**
 * The answer when supabase-js reports the call as an error: the Response is on
 * `context`. A request that never reached the function has none, and that is the
 * plain failure.
 */
async function errorAnswer(
  error: unknown,
): Promise<{ status: number; body: InviteWire }> {
  const response = (error as { context?: Response } | null)?.context;
  if (!response) return { status: 0, body: {} };
  const body = (await response.json().catch(() => ({}))) as InviteWire;
  return { status: response.status, body };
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

    async invite(email, confirmUserId): Promise<InviteOutcome> {
      const body: Record<string, string> = { email: email.trim() };
      if (confirmUserId) body.confirm_user_id = confirmUserId;
      const { data, error } = await client.functions.invoke('invite-admin', { body });
      if (error) {
        const answer = await errorAnswer(error);
        // 409 with 'exists' is not a failure: it is the question the screen asks
        // before it promotes an account that already belongs to someone
        if (answer.status === 409 && answer.body.error === 'exists') {
          return {
            kind: 'confirm',
            email: email.trim(),
            userId:
              typeof answer.body.user_id === 'string' ? answer.body.user_id : '',
            name:
              typeof answer.body.name === 'string' && answer.body.name.trim() !== ''
                ? answer.body.name
                : null,
            alreadyAdmin: answer.body.already_admin === true,
            createdAt:
              typeof answer.body.created_at === 'string' ? answer.body.created_at : null,
            neverSignedIn: answer.body.never_signed_in === true,
          };
        }
        throw new AdminsError(inviteFailureFrom(answer.status, { error: String(answer.body.error ?? '') }));
      }
      const answer = (data ?? {}) as InviteWire;
      if (answer.invited === undefined) throw new AdminsError('failed');
      return {
        kind: 'granted',
        email: typeof answer.email === 'string' ? answer.email : email.trim(),
        invited: answer.invited === true,
        alreadyAdmin: answer.already_admin === true,
      };
    },
  };
}
