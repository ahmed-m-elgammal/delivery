// Demo audit trail, for a build with no Supabase. Same filtering and paging as
// the real one, so the screen behaves the same without a database.
import { actorTextTerm, dayEnd, dayStart, orderCodeTerms, type AuditActor, type AuditEntry, type AuditPage, type AuditQuery } from '../domain/audit.ts';
import type { AuditRepository } from './audit-repository.ts';

const ACTORS: AuditActor[] = [
  { id: 'a1', name: 'Ali', phone: '+201000000001' },
  { id: 'a2', name: 'Mona', phone: '+201000000002' },
  { id: 'a3', name: 'Tarek', phone: '+201000000003' },
];

// The demo trail always sits inside today's local calendar day: the newest row
// is a few minutes old and the oldest is pulled back no further than local
// midnight. So the screen's "today" filter shows the whole trail at any hour,
// and no row is ever dated in the future.
const OLDEST_MINUTES = 320;

function insideToday(minutesAgo: number): string {
  const midnight = new Date();
  midnight.setHours(0, 0, 0, 0);
  const elapsed = Date.now() - midnight.getTime();
  const scale = Math.min(1, elapsed / (OLDEST_MINUTES * 60000));
  const at = Date.now() - Math.round(minutesAgo * scale) * 60000;
  return new Date(Math.max(at, midnight.getTime())).toISOString();
}

function entry(id: number, actor: AuditActor, action: string, tableName: string, rowId: string, orderCode: string | null, minutesAgo: number, diff: Record<string, unknown>): AuditEntry {
  return {
    id: String(id),
    actorId: actor.id,
    actorName: actor.name,
    action,
    tableName,
    rowId,
    diff,
    // the code the server resolves for a row about an order (0219, 0240)
    orderCode,
    at: insideToday(minutesAgo),
  };
}

const ROWS: AuditEntry[] = [
  entry(9, ACTORS[0], 'admin_record_refusal', 'order_parts', 'p-3f2a', 'MK-001069', 12, { reason: 'customer_refused', part_id: 'p-3f2a' }),
  entry(8, ACTORS[1], 'admin_cancel_order', 'orders', 'o-1188', 'MK-001065', 40, { reason: 'vendor_closed', parts: 2 }),
  entry(7, ACTORS[0], 'admin_assign_rider', 'orders', 'o-1187', 'MK-001064', 75, { rider_id: 'r-77', parts: 1 }),
  entry(6, ACTORS[2], 'admin_assign_rider', 'orders', 'o-1182', 'MK-001058', 140, { rider_id: 'r-12', parts: 3 }),
  entry(5, ACTORS[1], 'admin_record_refusal', 'order_parts', 'p-9c11', 'MK-001051', 190, { part_id: 'p-9c11' }),
  entry(4, ACTORS[2], 'admin_cancel_order', 'orders', 'o-1171', 'MK-001044', 260, { parts: 1 }),
  entry(3, ACTORS[0], 'admin_assign_rider', 'orders', 'o-1160', 'MK-001039', 320, { rider_id: 'r-77', parts: 1 }),
];

function inWindow(row: AuditEntry, query: AuditQuery): boolean {
  if (query.actorId && row.actorId !== query.actorId) return false;
  // the Who box narrows by what is typed, the same as the real repository
  const actorText = actorTextTerm(query.actorText ?? '').toLowerCase();
  if (actorText !== '') {
    const actor = ACTORS.find((candidate) => candidate.id === row.actorId);
    const matches =
      actor !== undefined &&
      (actor.name.toLowerCase().includes(actorText) || (actor.phone ?? '').includes(actorText));
    if (!matches) return false;
  }
  // and the order number narrows by the code the row is about, in every form
  // the real repository searches for: the rows hold the padded code (0134)
  const codes = orderCodeTerms(query.orderCode ?? '').map((code) => code.toLowerCase());
  const code = (row.orderCode ?? '').toLowerCase();
  if (codes.length > 0 && !codes.some((term) => code.includes(term))) return false;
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
