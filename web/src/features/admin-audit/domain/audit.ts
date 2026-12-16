// Admin audit log: a read-only window on audit_feed (0146), which is audit_log
// - the append-only trail every admin action writes - plus settings_history, so
// a change to the settings that price every order shows up beside the actions.
// Both tables carry an admin-only select policy (0017) and the view is
// security_invoker, so this screen still reads nothing a non-admin could not.

/** One audit_log row, as the screen shows it. */
export interface AuditEntry {
  /** bigserial, kept as text so it is a stable React key. */
  id: string;
  actorId: string | null;
  /** The actor's name, when the users lookup found one. */
  actorName: string | null;
  action: string;
  tableName: string | null;
  rowId: string | null;
  diff: Record<string, unknown> | null;
  at: string;
}

/** An admin the actor filter can pick. */
export interface AuditActor {
  id: string;
  name: string;
  phone: string | null;
}

export interface AuditQuery {
  actorId: string | null;
  /** '' means every action. */
  action: string;
  /** Local day 'YYYY-MM-DD', or '' for no bound. */
  from: string;
  to: string;
  offset: number;
  limit: number;
}

export interface AuditPage {
  rows: AuditEntry[];
  total: number;
  hasMore: boolean;
}

/** The actions the dashboard writes today. A code outside this list still shows, as its raw code. */
export const AUDIT_ACTIONS = [
  'admin_assign_rider',
  'admin_cancel_order',
  'admin_record_refusal',
  'admin_settle',
  'admin_payout',
  'settings_changed',
  'rider_requested',
  'rider_request_cancelled',
  'rider_approved',
  'rider_rejected',
  'rider_revoked',
  'rider_restored',
  'rider_added_by_admin',
  'rider_account_deleted',
  // 0209: the vendor actions that write and used to leave no row
  'admin_create_vendor',
  'admin_update_vendor',
  'admin_set_vendor_status',
  'admin_assign_vendor_staff',
  // 0210: the last two admin writes that left no row
  'admin_link_rider',
  'admin_clear_account_deletion',
] as const;

/**
 * The actions grouped the way the work is grouped: an order problem, a rider,
 * money handed over, or the rules themselves. The filter offers these families
 * instead of fourteen loose codes, and the row says which one it belongs to.
 */
export type AuditFamily = 'orders' | 'riders' | 'vendors' | 'money' | 'settings';

export const AUDIT_FAMILIES: ReadonlyArray<{
  family: AuditFamily;
  actions: ReadonlyArray<string>;
}> = [
  { family: 'orders', actions: ['admin_cancel_order', 'admin_record_refusal'] },
  {
    family: 'riders',
    actions: [
      'admin_assign_rider',
      'rider_requested',
      'rider_request_cancelled',
      'rider_approved',
      'rider_rejected',
      'rider_revoked',
      'rider_restored',
      'rider_added_by_admin',
      'rider_account_deleted',
      'admin_link_rider',
      'admin_clear_account_deletion',
    ],
  },
  {
    family: 'vendors',
    actions: [
      'admin_set_vendor_status',
      'admin_assign_vendor_staff',
      'admin_create_vendor',
      'admin_update_vendor',
    ],
  },
  { family: 'money', actions: ['admin_settle', 'admin_payout'] },
  { family: 'settings', actions: ['settings_changed'] },
];

export const AUDIT_PAGE_SIZE = 50;

/** How many actor suggestions the picker shows. */
export const ACTOR_MATCH_LIMIT = 8;

export type AuditFailure = 'notAllowed' | 'failed';

/** Thrown by the repository so the screen can word the failure instead of printing server text. */
export class AuditError extends Error {
  readonly code: AuditFailure;
  constructor(code: AuditFailure) {
    super(`audit:${code}`);
    this.code = code;
  }
}

export function auditFailureFor(error: { code?: string; message?: string } | null): AuditFailure {
  if (error && error.code === '42501') return 'notAllowed';
  return 'failed';
}

/** The local start of a day, as the timestamp the query compares against. */
export function dayStart(day: string): string | null {
  if (!/^\d{4}-\d{2}-\d{2}$/.test(day)) return null;
  const [year, month, date] = day.split('-').map(Number);
  return new Date(year, month - 1, date, 0, 0, 0, 0).toISOString();
}

/** The local end of a day, so a "to" day includes everything that happened on it. */
export function dayEnd(day: string): string | null {
  if (!/^\d{4}-\d{2}-\d{2}$/.test(day)) return null;
  const [year, month, date] = day.split('-').map(Number);
  return new Date(year, month - 1, date, 23, 59, 59, 999).toISOString();
}

/**
 * The local calendar day of a timestamp: one definition, in the shared formatter.
 * A relative path, not the '@/' alias: the node test runner reads these files
 * directly and does not know the alias.
 */
export { localDay } from '../../../lib/format.ts';

/** A filter is on when it would narrow the list. */
export function hasFilters(query: Pick<AuditQuery, 'actorId' | 'action' | 'from' | 'to'>): boolean {
  return Boolean(query.actorId) || query.action !== '' || query.from !== '' || query.to !== '';
}

/** A code the trail writes in snake_case reads as words: order_parts -> Order parts. */
export function humanizeCode(code: string): string {
  const words = code.replace(/_/g, ' ').trim();
  return words ? words.charAt(0).toUpperCase() + words.slice(1) : code;
}

/** An action code also carries its namespace, which the reader does not need:
 *  admin_assign_rider -> Assign rider. */
export function humanizeAction(code: string): string {
  return humanizeCode(code.replace(/^(admin|vendor|system)_/, ''));
}

/** Only a snake_case code is rewritten, so a name or a note keeps its own words. */
export function looksLikeCode(value: string): boolean {
  return /^[a-z][a-z0-9]*(_[a-z0-9]+)+$/.test(value);
}

function showValue(value: unknown): string {
  if (value === null || value === undefined) return '';
  if (Array.isArray(value)) return value.map(showValue).join(', ');
  if (typeof value === 'object') {
    try {
      return JSON.stringify(value);
    } catch {
      return '';
    }
  }
  return String(value);
}

/** The diff keys the dashboard writes, each with the label the screen shows. */
export const DIFF_KEY_LABELS: Record<string, string> = {
  part_id: 'admin.audit.key.part_id',
  order_id: 'admin.audit.key.order_id',
  reason: 'admin.audit.key.reason',
  rider_id: 'admin.audit.key.rider_id',
  parts: 'admin.audit.key.parts',
  // 0145: what a settle and a payout write
  account_type: 'admin.audit.key.account_type',
  account_id: 'admin.audit.key.account_id',
  amount: 'admin.audit.key.amount',
  method: 'admin.audit.key.method',
  // 0146: a settings change writes what it was and what it became
  old: 'admin.audit.key.old',
  new: 'admin.audit.key.new',
  // 0208/0210: the vendor and rider actions. A key with no label here is shown
  // as its raw code, and in an Arabic row that is an English identifier in the
  // middle of a sentence. tests/adminAuditDiffKeys.test.ts reads every key the
  // migrations can write and fails on one that is missing, so this list is not
  // maintained by memory.
  vendor_id: 'admin.audit.key.vendor_id',
  user_id: 'admin.audit.key.user_id',
  role: 'admin.audit.key.role',
  old_role: 'admin.audit.key.old_role',
  slug: 'admin.audit.key.slug',
  type_code: 'admin.audit.key.type_code',
  delivery_mode: 'admin.audit.key.delivery_mode',
  commission_pct: 'admin.audit.key.commission_pct',
  name_changed: 'admin.audit.key.name_changed',
  supports_pickup: 'admin.audit.key.supports_pickup',
  requested_at: 'admin.audit.key.requested_at',
  // older than this screen, and still on the trail: promos, rider decisions,
  // a confirmed order
  code: 'admin.audit.key.code',
  applies_to: 'admin.audit.key.applies_to',
  discount_type: 'admin.audit.key.discount_type',
  value: 'admin.audit.key.value',
  max_discount: 'admin.audit.key.max_discount',
  total_limit: 'admin.audit.key.total_limit',
  reuse_mode: 'admin.audit.key.reuse_mode',
  expires_at: 'admin.audit.key.expires_at',
  starts_at: 'admin.audit.key.starts_at',
  active: 'admin.audit.key.active',
  from: 'admin.audit.key.from',
  to: 'admin.audit.key.to',
  status_from: 'admin.audit.key.status_from',
  status_to: 'admin.audit.key.status_to',
  previous_status: 'admin.audit.key.previous_status',
  by: 'admin.audit.key.by',
  note: 'admin.audit.key.note',
  released_by: 'admin.audit.key.released_by',
  parts_auto_accepted: 'admin.audit.key.parts_auto_accepted',
  source: 'admin.audit.key.source',
  request_generation: 'admin.audit.key.request_generation',
  decision_revision: 'admin.audit.key.decision_revision',
  overrode_decision: 'admin.audit.key.overrode_decision',
  // 0204/0206: a role code redeemed or created, and the route a rider came in
  // by. These were merged before this guard existed, so they read as raw codes
  // in both languages until it looked.
  code_id: 'admin.audit.key.code_id',
  uses: 'admin.audit.key.uses',
  via: 'admin.audit.key.via',
};

/**
 * A key whose value is null on purpose says so in words. The unlink writes
 * `vendor_id: null` and that row is the whole point of the unlink; dropping the
 * key left the row saying "no details recorded", so the trail could not tell a
 * link from an unlink. Anything not named here falls back to a plain "Nothing",
 * which is what an empty before/after on a settings change means.
 */
export const DIFF_NULL_LABELS: Record<string, string> = {
  vendor_id: 'admin.audit.none.vendor_id',
};

export const DIFF_NULL_FALLBACK = 'admin.audit.none';

/**
 * Reason codes the server may write. A reason an admin typed is free text and
 * shows as written: only these known codes get a translated label.
 */
export const REASON_LABELS: Record<string, string> = {
  customer_refused: 'admin.audit.reason.customer_refused',
  vendor_closed: 'admin.audit.reason.vendor_closed',
  out_of_stock: 'admin.audit.reason.out_of_stock',
  wrong_address: 'admin.audit.reason.wrong_address',
};

export function diffKeyLabel(key: string): string | null {
  return DIFF_KEY_LABELS[key] ?? null;
}

export function reasonLabel(value: string): string | null {
  return REASON_LABELS[value] ?? null;
}

export interface DiffPair {
  key: string;
  value: string;
  /** i18n key for a known diff key, null to show the key as it came. */
  keyLabelKey: string | null;
  /** i18n key for a known reason code, null to show the value as written. */
  valueLabelKey: string | null;
}

/** The diff as readable pairs. Long values are cut so one row stays one line, and
 *  a null value keeps its key and reads as a word rather than disappearing. */
export function describeDiff(diff: Record<string, unknown> | null): DiffPair[] {
  if (!diff) return [];
  return Object.entries(diff).map(([key, value]) => {
    const raw = showValue(value);
    const text = looksLikeCode(raw) ? humanizeCode(raw) : raw;
    return {
      key,
      value: text.length > 80 ? `${text.slice(0, 79)}…` : text,
      keyLabelKey: diffKeyLabel(key),
      valueLabelKey:
        value === null || value === undefined
          ? (DIFF_NULL_LABELS[key] ?? DIFF_NULL_FALLBACK)
          : typeof value === 'boolean'
            ? value
              ? 'admin.audit.yes'
              : 'admin.audit.no'
            : key === 'reason'
              ? reasonLabel(raw)
              : null,
    };
  });
}

export interface AuditRowPayload {
  id: number | string;
  actor_id: string | null;
  action: string;
  table_name: string | null;
  row_id: string | null;
  diff: Record<string, unknown> | null;
  at: string;
}

/** Turn a database row into the screen's shape. The actor name comes from the caller's lookup. */
export function parseAuditRow(row: AuditRowPayload, names: Record<string, string> = {}): AuditEntry {
  const actorId = row.actor_id ?? null;
  return {
    id: String(row.id),
    actorId,
    actorName: actorId ? (names[actorId] ?? null) : null,
    action: row.action,
    tableName: row.table_name ?? null,
    rowId: row.row_id ?? null,
    diff: row.diff ?? null,
    at: row.at,
  };
}

/** A person's label in the actor picker: name first, then phone, then a short id. */
export function actorLabel(row: {
  id: string;
  display_name?: string | null;
  phone?: string | null;
  email?: string | null;
}): string {
  const name = (row.display_name ?? '').trim();
  if (name !== '') return name;
  const phone = (row.phone ?? '').trim();
  if (phone !== '') return phone;
  const email = (row.email ?? '').trim();
  if (email !== '') return email;
  return row.id.slice(0, 8);
}

/**
 * The record cell: the feed's own id, '#audit:1234' or '#settings:56'.
 * audit_feed (0146) prefixes ids so two tables' bigserials can share one page.
 * The row used to pass the id through Number() and print '#NaN' on every line;
 * an id is an opaque key, never a number to format or a digit to localize.
 */
export function recordCell(id: string): string {
  return `#${id}`;
}

/**
 * Who a row names. A row that recorded no actor at all says so; a row whose
 * actor did not resolve in the name lookup shows the id it did record, so two
 * different admins never read as the same "Unknown admin" and the row stays
 * traceable to whoever made the change.
 */
export function actorNameOr(
  actorName: string | null,
  actorId: string | null,
  unknown: string,
): string {
  if (actorName) return actorName;
  if (actorId) return actorId.slice(0, 8);
  return unknown;
}

/** PostgREST reads `or=(...)` as syntax, so the search text may not carry its punctuation. */
export function actorSearchTerm(text: string): string {
  return text
    .replace(/[(),*%\\]/g, ' ')
    .replace(/\s+/g, ' ')
    .trim();
}
