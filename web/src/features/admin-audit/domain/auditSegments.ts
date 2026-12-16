// The parts of a diff value that are statements rather than scalars: a payer
// with the cost line it bears, or a ledger row with what it is, whose account
// and how much moved. Split from audit.ts, which owns the row itself.
import {
  ACCOUNT_LABELS,
  COST_LINE_LABELS,
  ENTRY_TYPE_LABELS,
  PAYER_LABELS,
} from './auditLabels.ts';

/** A code the trail writes in snake_case reads as words: order_parts -> Order parts. */
export function humanizeCode(code: string): string {
  const words = code.replace(/_/g, ' ').trim();
  return words ? words.charAt(0).toUpperCase() + words.slice(1) : code;
}

/**
 * One statement inside a diff value that is a list rather than a scalar: a
 * payer with the cost line it pays for, or a ledger row with what it is, whose
 * account and how much moved.
 */
export interface DiffSegment {
  /** i18n key naming the thing: a cost line, or a ledger entry type. */
  labelKey?: string;
  /** A name no dictionary knows, shown as words rather than as a raw key. */
  labelText?: string;
  /** i18n key for a code the dictionaries know. */
  valueKey?: string;
  /** A code no dictionary knows, shown as words rather than as a raw key. */
  valueText?: string;
  /** Money in piasters, formatted by the caller's locale. */
  piasters?: number;
}

/** The three cost lines 0216 writes into old_payers / new_payers, in its order. */
export interface DiffPair {
  key: string;
  value: string;
  /** i18n key for a known diff key, null to show the key as it came. */
  keyLabelKey: string | null;
  /** i18n key for a known reason code, null to show the value as written. */
  valueLabelKey: string | null;
  /**
   * Present when the value is a list that only makes sense with its parts
   * named. The screen then renders these instead of [value]: a payer alone
   * reads "customer, customer, " and a ledger row alone reads as a cut-off
   * JSON fragment.
   */
  segments?: DiffSegment[];
}

const PAYER_SLOTS = ['delivery_fee', 'food', 'returnable'] as const;

/** A code as the name of something, or as words when no dictionary knows it. */
function asName(code: unknown, labels: Record<string, string>): Pick<DiffSegment, 'labelKey' | 'labelText'> {
  if (typeof code !== 'string' || code === '') return {};
  const key = labels[code];
  return key ? { labelKey: key } : { labelText: humanizeCode(code) };
}

/** A code as the value of a statement, or as words when no dictionary knows it. */
function asValue(code: unknown, labels: Record<string, string>): Pick<DiffSegment, 'valueKey' | 'valueText'> {
  if (typeof code !== 'string' || code === '') return {};
  const key = labels[code];
  return key ? { valueKey: key } : { valueText: humanizeCode(code) };
}

/** A payers array as statements: each payer with the cost line it bears. */
export function payerSegments(value: unknown): DiffSegment[] {
  if (!Array.isArray(value)) return [];
  const segments: DiffSegment[] = [];
  value.forEach((entry, index) => {
    if (typeof entry !== 'string' || entry === '') return;
    const slot = PAYER_SLOTS[index];
    segments.push({
      ...(slot ? asName(slot, COST_LINE_LABELS) : {}),
      ...asValue(entry, PAYER_LABELS),
    });
  });
  return segments;
}

/** money_moved (0216) as statements: what moved, on whose account, by how much. */
export function moneySegments(value: unknown): DiffSegment[] {
  if (!Array.isArray(value)) return [];
  return value.map((row) => {
    const entry = (row ?? {}) as Record<string, unknown>;
    const amount = typeof entry.amount === 'number' ? entry.amount : Number(entry.amount ?? 0);
    return {
      ...asName(entry.entry_type, ENTRY_TYPE_LABELS),
      ...asValue(entry.account, ACCOUNT_LABELS),
      piasters: Number.isFinite(amount) ? amount : 0,
    };
  });
}
