// A pending menu proposal as the admin reads it. The proposed jsonb is what
// the vendor import queued (see menu-import/domain/proposals.ts); anything
// missing or odd in it shows as blank, never as a thrown error, so one bad row
// cannot hide the rest of the queue.
export type LocalizedText = { ar?: string; en?: string };

export interface PendingVariant {
  label: LocalizedText | null;
  pricePiasters: number;
  available: boolean;
}

export interface PendingEdit {
  id: string;
  vendorName: LocalizedText;
  name: LocalizedText;
  category: LocalizedText;
  variants: PendingVariant[];
  /** R2 key of the menu photo this came from (photo import), or null. */
  photoKey: string | null;
  submittedAt: string;
}

export type ApprovalFailure = 'notAllowed' | 'gone' | 'invalid' | 'failed';

export class ApprovalError extends Error {
  readonly code: ApprovalFailure;
  constructor(code: ApprovalFailure) {
    super(code);
    this.code = code;
  }
}

function text(value: unknown): LocalizedText {
  if (typeof value !== 'object' || value === null) return {};
  const source = value as Record<string, unknown>;
  const out: LocalizedText = {};
  if (typeof source.ar === 'string' && source.ar !== '') out.ar = source.ar;
  if (typeof source.en === 'string' && source.en !== '') out.en = source.en;
  return out;
}

/** The text in the reader's language, falling back to the other one. */
export function pick(value: LocalizedText | null, locale: 'ar' | 'en'): string {
  if (!value) return '';
  return (locale === 'ar' ? value.ar || value.en : value.en || value.ar) ?? '';
}

export interface PendingEditRow {
  id: string;
  proposed: unknown;
  submitted_at: string;
  vendors?: { name?: unknown } | { name?: unknown }[] | null;
}

export function parseEdit(row: PendingEditRow): PendingEdit {
  const proposed = (typeof row.proposed === 'object' && row.proposed !== null ? row.proposed : {}) as Record<string, unknown>;
  const rawVariants = Array.isArray(proposed.variants) ? proposed.variants : [];
  const vendor = Array.isArray(row.vendors) ? row.vendors[0] : row.vendors;
  return {
    id: row.id,
    vendorName: text(vendor?.name),
    name: text(proposed.name),
    category: text(proposed.category),
    submittedAt: row.submitted_at,
    photoKey: typeof proposed.photo_ref === 'string' && proposed.photo_ref.startsWith('menus/') ? proposed.photo_ref : null,
    variants: rawVariants.map((raw) => {
      const variant = (typeof raw === 'object' && raw !== null ? raw : {}) as Record<string, unknown>;
      const label = text(variant.label);
      return {
        label: label.ar || label.en ? label : null,
        pricePiasters: typeof variant.price === 'number' ? variant.price : 0,
        available: variant.is_available !== false,
      };
    }),
  };
}

/** Postgres error codes the approve and reject functions raise, as one reason each. */
export function failureFor(error: { code?: string }): ApprovalFailure {
  switch (error.code) {
    case '42501':
      return 'notAllowed';
    case 'P0001':
    case 'P0002':
      return 'gone';
    case '22023':
    case '0A000':
      return 'invalid';
    default:
      return 'failed';
  }
}
