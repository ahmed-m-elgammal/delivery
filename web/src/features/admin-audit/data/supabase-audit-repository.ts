import type { SupabaseClient } from '@supabase/supabase-js';
import {
  ACTOR_MATCH_LIMIT,
  actorLabel,
  actorSearchTerm,
  AuditError,
  auditFailureFor,
  dayEnd,
  dayStart,
  parseAuditRow,
  type AuditActor,
  type AuditEntry,
  type AuditRowPayload,
  type AuditPage,
  type AuditQuery,
} from '../domain/audit.ts';
import type { AuditRepository } from './audit-repository.ts';

const ROW_COLUMNS = 'id, actor_id, action, table_name, row_id, diff, at, order_code';

interface ActorRow {
  id: string;
  display_name: string | null;
  phone: string | null;
  email: string | null;
}

/** Names for the actors on this page, in one extra read. audit_log has no foreign key to users. */
async function actorNames(client: SupabaseClient, rows: AuditEntry[]): Promise<Record<string, string>> {
  const ids = [...new Set(rows.map((row) => row.actorId).filter((id): id is string => Boolean(id)))];
  if (ids.length === 0) return {};
  const { data, error } = await client.from('users').select('id, display_name, phone, email').in('id', ids);
  // A failed names read used to answer {} and leave the page showing every row
  // as "Unknown admin" - a confident lie, and the same fault as a trail with a
  // row missing, one layer up. The trail itself did load, so this is 'failed'
  // (could not load) even when the database refuses the read: the admin is
  // allowed to see the trail, and a permission code from the names read must
  // not tell them otherwise.
  if (error) throw new AuditError('failed');
  const names: Record<string, string> = {};
  for (const row of (data ?? []) as ActorRow[]) names[row.id] = actorLabel(row);
  return names;
}

/** Runs on the signed-in admin's session; a non-admin gets 42501 back. */
export function createSupabaseAuditRepository(client: SupabaseClient): AuditRepository {
  return {
    async list(query: AuditQuery): Promise<AuditPage> {
      let request = client
        // audit_feed (0146): audit_log plus settings_history in one shape
        .from('audit_feed')
        .select(ROW_COLUMNS, { count: 'exact' })
        .order('at', { ascending: false })
        .order('id', { ascending: false });
      if (query.actorId) request = request.eq('actor_id', query.actorId);
      if (query.action !== '') request = request.eq('action', query.action);
      const from = dayStart(query.from);
      if (from) request = request.gte('at', from);
      const to = dayEnd(query.to);
      if (to) request = request.lte('at', to);

      const { data, error, count } = await request.range(query.offset, query.offset + query.limit - 1);
      if (error) throw new AuditError(auditFailureFor(error));

      const raw = (data ?? []) as AuditRowPayload[];
      const bare = raw.map((row) => parseAuditRow(row));
      const names = await actorNames(client, bare);
      const rows = raw.map((row) => parseAuditRow(row, names));
      const total = typeof count === 'number' ? count : rows.length;
      return { rows, total, hasMore: query.offset + rows.length < total };
    },

    async searchActors(text: string): Promise<AuditActor[]> {
      const term = actorSearchTerm(text);
      if (term.length < 2) return [];
      const pattern = `%${term}%`;
      const { data, error } = await client
        .from('users')
        .select('id, display_name, phone, email')
        .or(`display_name.ilike.${pattern},phone.ilike.${pattern},email.ilike.${pattern}`)
        .limit(ACTOR_MATCH_LIMIT);
      if (error) return [];
      return ((data ?? []) as ActorRow[]).map((row) => ({
        id: row.id,
        name: actorLabel(row),
        phone: row.phone,
      }));
    },
  };
}
