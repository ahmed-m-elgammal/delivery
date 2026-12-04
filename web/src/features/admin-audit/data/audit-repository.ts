// Seam for the audit screen. The Supabase version reads audit_log on the
// signed-in admin's own session; row level security (0017) only lets an admin
// see it, so a non-admin gets 42501 back instead of rows.
import type { AuditActor, AuditPage, AuditQuery } from '../domain/audit.ts';

export interface AuditRepository {
  list(query: AuditQuery): Promise<AuditPage>;
  /** Admins whose name, phone or email contains the text, for the actor filter. */
  searchActors(text: string): Promise<AuditActor[]>;
}
