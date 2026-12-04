// A customer who refuses an order at the door: the admin records it on the part
// (admin_record_refusal, 0065). The server cancels the part and writes the money
// entries, so the screen asks for a confirmation first and words each refusal.

export const REFUSAL_REASON_MAX = 200;

export type RefusalFailure =
  | 'tooLong'
  | 'partNotFound'
  | 'alreadyRecorded'
  | 'closed'
  | 'notAllowed'
  | 'unavailable';

export type RefusalResult = { ok: true } | { ok: false; reason: RefusalFailure };

/** One vendor part of an order: the unit a refusal is recorded on. */
export interface OrderPart {
  id: string;
  vendorNameAr: string;
  vendorNameEn: string;
  statusCode: string;
}

const CODES: Record<string, RefusalFailure> = {
  refusal_reason_too_long: 'tooLong',
  refusal_part_not_found: 'partNotFound',
  refusal_already_recorded: 'alreadyRecorded',
  refusal_part_closed: 'closed',
  not_admin: 'notAllowed',
  not_signed_in: 'notAllowed',
};

/** The server's 'admin_orders:<code>' message as a failure the screen words; never server text. */
export function refusalFailureFor(error: { message?: string; code?: string } | null): RefusalFailure {
  const match = /admin_orders:([a-z_]+)/.exec(error?.message ?? '');
  const mapped = match ? CODES[match[1] ?? ''] : undefined;
  if (mapped) return mapped;
  return error?.code === '42501' ? 'notAllowed' : 'unavailable';
}

/** Checked before the call so the form can say so without a round trip. */
export function reasonProblem(reason: string): RefusalFailure | null {
  return reason.trim().length > REFUSAL_REASON_MAX ? 'tooLong' : null;
}
