import type { SupabaseClient } from '@supabase/supabase-js';
import {
  failureFor,
  type ClosureRow,
  type HoursFailure,
  type HoursRow,
} from '../domain/hours';

export class HoursError extends Error {
  readonly code: HoursFailure;
  constructor(code: HoursFailure) {
    super(code);
    this.code = code;
  }
}

export interface WeekRowInput {
  weekday: number;
  opens: string;
  closes: string;
}

export interface NewClosure {
  startsAt: string;
  endsAt: string;
  reasonAr: string;
  reasonEn: string;
}

export interface HoursRepository {
  /** The saved week and the closures of one branch. */
  load(branchId: string): Promise<{ rows: HoursRow[]; closures: ClosureRow[] }>;
  /** Replaces the whole week. Answers with the rows the server now holds. */
  saveWeek(branchId: string, rows: WeekRowInput[]): Promise<void>;
  addClosure(branchId: string, closure: NewClosure): Promise<ClosureRow>;
  removeClosure(closureId: string): Promise<void>;
}

interface ClosureDbRow {
  id: string;
  starts_at: string;
  ends_at: string;
  reason: { ar?: unknown; en?: unknown } | string | null;
}

function text(value: unknown): string {
  return typeof value === 'string' ? value : '';
}

function parseClosure(row: ClosureDbRow): ClosureRow {
  // reason is jsonb since 0042; an older text value still reads as a string
  const reason =
    typeof row.reason === 'object' && row.reason !== null
      ? { ar: text(row.reason.ar), en: text(row.reason.en) }
      : { ar: '', en: '' };
  return {
    id: row.id,
    startsAt: row.starts_at,
    endsAt: row.ends_at,
    reasonAr: reason.ar,
    reasonEn: reason.en,
  };
}

/**
 * Runs on the signed-in vendor's own session. Reading hours and closures is
 * allowed by the read policies; writing is only the functions from migration
 * 0042, which check that the caller belongs to the branch's vendor and answer
 * a 'set_branch_hours:<code>' / 'branch_closure:<code>' message on refusal.
 */
export function createSupabaseHoursRepository(client: SupabaseClient): HoursRepository {
  return {
    async load(branchId) {
      const [hours, closures] = await Promise.all([
        client.from('branch_hours').select('branch_id, weekday, opens, closes').eq('branch_id', branchId),
        client
          .from('branch_closures')
          .select('id, starts_at, ends_at, reason')
          .eq('branch_id', branchId)
          .order('starts_at', { ascending: true }),
      ]);
      if (hours.error) throw new HoursError(failureFor(hours.error.message));
      if (closures.error) throw new HoursError(failureFor(closures.error.message));
      const rows = ((hours.data ?? []) as { branch_id: string; weekday: number; opens: string; closes: string }[]).map(
        (row) => ({
          branchId: row.branch_id,
          weekday: row.weekday,
          opens: row.opens,
          closes: row.closes,
        }),
      );
      return { rows, closures: ((closures.data ?? []) as ClosureDbRow[]).map(parseClosure) };
    },

    async saveWeek(branchId, rows) {
      const { error } = await client.rpc('set_branch_hours', {
        p_branch_id: branchId,
        p_hours: rows,
      });
      if (error) throw new HoursError(failureFor(error.message));
    },

    async addClosure(branchId, closure) {
      const { data, error } = await client.rpc('add_branch_closure', {
        p_branch_id: branchId,
        p_starts_at: closure.startsAt,
        p_ends_at: closure.endsAt,
        p_reason: { ar: closure.reasonAr, en: closure.reasonEn },
      });
      if (error) throw new HoursError(failureFor(error.message));
      return {
        id: String(data),
        startsAt: closure.startsAt,
        endsAt: closure.endsAt,
        reasonAr: closure.reasonAr,
        reasonEn: closure.reasonEn,
      };
    },

    async removeClosure(closureId) {
      const { error } = await client.rpc('remove_branch_closure', { p_closure_id: closureId });
      if (error) throw new HoursError(failureFor(error.message));
    },
  };
}
