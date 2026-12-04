import type { SupabaseClient } from '@supabase/supabase-js';
import { cairoDayIso } from '@/features/hours/domain/hours';
import { hoursRepository } from '@/features/hours/data';
import {
  branchFailureFor,
  type Branch,
  type BranchClosure,
  type BranchFailure,
  type BranchInput,
} from '../domain/branch';

export class BranchError extends Error {
  readonly code: BranchFailure;
  constructor(code: BranchFailure) {
    super(code);
    this.code = code;
  }
}

export interface BranchRepository {
  /** The branch row and the closures that have not ended yet. */
  load(branchId: string): Promise<Branch>;
  /** Writes the vendor's own fields. Answers with the row the server now holds. */
  save(branchId: string, input: BranchInput): Promise<Branch>;
}

interface Bilingual {
  ar?: unknown;
  en?: unknown;
}

interface BranchDbRow {
  id: string;
  name: string | null;
  address: string | null;
  name_i18n: Bilingual | null;
  address_i18n: Bilingual | null;
  phones: string[] | null;
  prep_time_min: number | null;
  is_active: boolean;
}

const text = (value: unknown): string => (typeof value === 'string' ? value : '');

/** Both languages from the jsonb value; a row saved before 0051 has only the text column. */
function bilingual(value: Bilingual | null, fallback: string | null) {
  if (value && typeof value === 'object') return { ar: text(value.ar), en: text(value.en) };
  return { ar: fallback ?? '', en: fallback ?? '' };
}

/** A closure covers whole Cairo days; its end is the midnight after the last one. */
function toBranchClosure(row: {
  id: string;
  startsAt: string;
  endsAt: string;
  reasonAr: string;
  reasonEn: string;
}): BranchClosure {
  return {
    id: row.id,
    startsAt: cairoDayIso(new Date(row.startsAt).getTime()),
    endsAt: cairoDayIso(new Date(row.endsAt).getTime() - 1),
    reasonAr: row.reasonAr,
    reasonEn: row.reasonEn,
  };
}

function toBranch(row: BranchDbRow, closures: BranchClosure[]): Branch {
  const name = bilingual(row.name_i18n, row.name);
  const address = bilingual(row.address_i18n, row.address);
  return {
    id: row.id,
    nameAr: name.ar,
    nameEn: name.en,
    addressAr: address.ar,
    addressEn: address.en,
    phones: row.phones ?? [],
    prepTimeMin: row.prep_time_min ?? 0,
    isActive: row.is_active,
    closures,
  };
}

async function upcomingClosures(branchId: string): Promise<BranchClosure[]> {
  const { closures } = await hoursRepository.load(branchId);
  const now = Date.now();
  return closures
    .filter((closure) => new Date(closure.endsAt).getTime() > now)
    .map(toBranchClosure);
}

/**
 * Runs on the signed-in vendor's own session. Reading the row is allowed by the
 * read policy; writing is only update_vendor_branch (0051), which limits the
 * columns a vendor can change.
 */
export function createSupabaseBranchRepository(client: SupabaseClient): BranchRepository {
  async function read(branchId: string): Promise<Branch> {
    const { data, error } = await client
      .from('vendor_branches')
      .select('id, name, address, name_i18n, address_i18n, phones, prep_time_min, is_active')
      .eq('id', branchId)
      .maybeSingle();
    if (error) throw new BranchError(branchFailureFor(error.message));
    if (!data) throw new BranchError('branchNotFound');
    return toBranch(data as BranchDbRow, await upcomingClosures(branchId));
  }

  return {
    load: read,
    async save(branchId, input) {
      const { error } = await client.rpc('update_vendor_branch', {
        p_branch_id: branchId,
        p_name: { ar: input.nameAr.trim(), en: input.nameEn.trim() },
        p_address: { ar: input.addressAr.trim(), en: input.addressEn.trim() },
        p_phones: input.phones,
        p_prep_time_min: input.prepTimeMin,
      });
      if (error) throw new BranchError(branchFailureFor(error.message));
      return read(branchId);
    },
  };
}
