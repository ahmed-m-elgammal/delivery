// A customer who refuses an order at the door: the admin records it on the part
// (admin_record_refusal, 0215), which is a thin wrapper over order_part_outcome
// (0214). The server moves the part to its refused step and writes the money, so
// the screen asks for a confirmation first and words each refusal.
//
// The reason is a CODE from refusal_reasons, not free text: 0215 takes
// p_reason_code and the policy map is keyed on it. The admin's own words go in
// the note, which only an admin reads (audit_log.diff).

/** The server caps the note at 200 characters (0215). */
export const REFUSAL_REASON_MAX = 200;

export type RefusalFailure =
  | 'tooLong'
  | 'noReason'
  | 'partNotFound'
  | 'alreadyRecorded'
  | 'closed'
  | 'wrongStep'
  | 'reasonNotAllowed'
  | 'held'
  | 'unknownReason'
  | 'notAllowed'
  | 'unavailable';

/** A reason the admin may pick: the code the server stores and both names. */
export interface RefusalReason {
  code: string;
  nameAr: string;
  nameEn: string;
  actors: string[];
}

export type RefusalResult = { ok: true } | { ok: false; reason: RefusalFailure };

/** One vendor part of an order: the unit a refusal is recorded on. */
export interface OrderPart {
  id: string;
  vendorNameAr: string;
  vendorNameEn: string;
  statusCode: string;
}

/**
 * The server's message as a failure the screen words; never server text. The
 * outcome function raises 'outcome:<code>' (0214) and the admin guard raises
 * 'admin_orders:<code>' (0053), so both namespaces are here.
 */
const CODES: Record<string, RefusalFailure> = {
  'outcome:wrong_step': 'wrongStep',
  'outcome:reason_not_allowed': 'reasonNotAllowed',
  'outcome:part_held': 'held',
  'outcome:already_recorded': 'alreadyRecorded',
  'outcome:unknown_reason': 'unknownReason',
  'outcome:not_recorded': 'partNotFound',
  'outcome:not_changeable': 'closed',
  'admin_orders:not_admin': 'notAllowed',
  'admin_orders:not_signed_in': 'notAllowed',
  'admin_orders:refusal_part_not_found': 'partNotFound',
  'admin_orders:refusal_already_recorded': 'alreadyRecorded',
  'refusal_policy:unknown_reason': 'unknownReason',
};

export function refusalFailureFor(error: { message?: string; code?: string } | null): RefusalFailure {
  const message = (error?.message ?? '').trim();
  for (const [code, failure] of Object.entries(CODES)) {
    if (message.startsWith(code)) return failure;
  }
  return error?.code === '42501' ? 'notAllowed' : 'unavailable';
}

/** Checked before the call so the form can say so without a round trip. */
export function noteProblem(note: string): RefusalFailure | null {
  return note.trim().length > REFUSAL_REASON_MAX ? 'tooLong' : null;
}

/** A reason is required: the code is what the payer map and the vendor see. */
export function reasonProblem(reasonCode: string): RefusalFailure | null {
  return reasonCode.trim() === '' ? 'noReason' : null;
}
