// Demo audit trail, for a build with no Supabase. Same filtering and paging as
// the real one, so the screen behaves the same without a database.
import { dayEnd, dayStart, type AuditActor, type AuditEntry, type AuditPage, type AuditQuery } from '../domain/audit.ts';
import type { AuditRepository } from './audit-repository.ts';

const ACTORS: AuditActor[] = [
  { id: 'a1', name: 'Ali', phone: '+201000000001' },
  { id: 'a2', name: 'Mona', phone: '+201000000002' },
  { id: 'a3', name: 'Tarek', phone: '+201000000003' },
];

function entry(id: number, actor: AuditActor, action: string, tableName: string, rowId: string, minutesAgo: number, diff: Record<string, unknown>): AuditEntry {
  return {
    id: String(id),
    actorId: actor.id,
    actorName: actor.name,
    action,
    tableName,
    rowId,
    diff,
    at: new Date(Date.now() - minutesAgo * 60000).toISOString(),
  };
}

const ROWS: AuditEntry[] = [
  entry(9, ACTORS[0], 'admin_record_refusal', 'order_parts', 'p-3f2a', 12, { reason: 'customer refused', part_id: 'p-3f2a' }),
  entry(8, ACTORS[1], 'admin_cancel_order', 'orders', 'o-1188', 40, { reason: 'vendor closed', parts: 2 }),
  entry(7, ACTORS[0], 'admin_assign_rider', 'orders', 'o-1187', 75, { rider_id: 'r-77', parts: 1 }),
  entry(6, ACTORS[2], 'admin_assign_rider', 'orders', 'o-1182', 140, { rider_id: 'r-12', parts: 3 }),
  entry(5, ACTORS[1], 'admin_record_refusal', 'order_parts', 'p-9c11', 190, { part_id: 'p-9c11' }),
  entry(4, ACTORS[2], 'admin_cancel_order', 'orders', 'o-1171', 260, { parts: 1 }),
  entry(3, ACTORS[0], 'admin_assign_rider', 'orders', 'o-1160', 320, { rider_id: 'r-77', parts: 1 }),
];

function inWindow(row: AuditEntry, query: AuditQuery): boolean {
  if (query.actorId && row.actorId !== query.actorId) return false;
  if (query.action !== '' && row.action !== query.action) return false;
  const from = dayStart(query.from);
  if (from && new Date(row.at).getTime() < new Date(from).getTime()) return false;
  const to = dayEnd(query.to);
  if (to && new Date(row.at).getTime() > new Date(to).getTime()) return false;
  return true;
}

export const adminAuditRepository: AuditRepository = {
  list(query: AuditQuery): Promise<AuditPage> {
    const matched = ROWS.filter((row) => inWindow(row, query));
    const rows = matched.slice(query.offset, query.offset + query.limit);
    return Promise.resolve({
      rows,
      total: matched.length,
      hasMore: query.offset + rows.length < matched.length,
    });
  },
  searchActors(text: string): Promise<AuditActor[]> {
    const term = text.trim().toLowerCase();
    if (term.length < 2) return Promise.resolve([]);
    return Promise.resolve(
      ACTORS.filter(
        (actor) => actor.name.toLowerCase().includes(term) || (actor.phone ?? '').includes(term),
      ),
    );
  },
};
