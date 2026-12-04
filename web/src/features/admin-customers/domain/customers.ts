// Admin customers list (migration 0066): who has ordered, how many orders came
// to what, and how many refusals count against them right now. The server owns
// the flag rule (settings refusal_flag_count inside refusal_window_days), so
// nothing here recomputes it: the screen shows `flagged` as sent.
export interface AdminCustomer {
  id: string;
  name: string;
  email: string;
  phone: string;
  orders: number;
  delivered: number;
  lost: number;
  open: number;
  /** ISO timestamp of the latest order, or null. */
  lastOrderAt: string | null;
  /** Refusals inside the window: the number the flag is judged on. */
  refusals: number;
  refusalsTotal: number;
  lastRefusalAt: string | null;
  /** The live answer from the server. */
  flagged: boolean;
  isBlocked: boolean;
}

export interface CustomersPage {
  /** Refusals inside the window that flag a customer. */
  flagAt: number;
  windowDays: number;
  /** Customers matching the search and filter, across all pages. */
  total: number;
  limit: number;
  offset: number;
  rows: AdminCustomer[];
}

export interface RawCustomerRow {
  id: string;
  name?: string | null;
  email?: string | null;
  phone?: string | null;
  orders?: number | string | null;
  delivered?: number | string | null;
  lost?: number | string | null;
  open?: number | string | null;
  last_order_at?: string | null;
  refusals?: number | string | null;
  refusals_total?: number | string | null;
  last_refusal_at?: string | null;
  flagged?: boolean | null;
  is_blocked?: boolean | null;
}

export interface RawCustomersPage {
  flag_at?: number | string | null;
  window_days?: number | string | null;
  total?: number | string | null;
  limit?: number | string | null;
  offset?: number | string | null;
  rows?: RawCustomerRow[] | null;
}

export const PAGE_SIZE = 25;

const str = (value: unknown): string => (typeof value === 'string' ? value.trim() : '');

function count(value: unknown): number {
  const n = Number(value ?? 0);
  return Number.isFinite(n) && n > 0 ? Math.round(n) : 0;
}

export function parseCustomer(row: RawCustomerRow): AdminCustomer {
  return {
    id: row.id,
    name: str(row.name),
    email: str(row.email),
    phone: str(row.phone),
    orders: count(row.orders),
    delivered: count(row.delivered),
    lost: count(row.lost),
    open: count(row.open),
    lastOrderAt: row.last_order_at ?? null,
    refusals: count(row.refusals),
    refusalsTotal: count(row.refusals_total),
    lastRefusalAt: row.last_refusal_at ?? null,
    flagged: row.flagged === true,
    isBlocked: row.is_blocked === true,
  };
}

export function parseCustomersPage(raw: RawCustomersPage | null | undefined): CustomersPage {
  const rows = (raw?.rows ?? []).map(parseCustomer);
  return {
    flagAt: count(raw?.flag_at),
    windowDays: count(raw?.window_days),
    total: count(raw?.total),
    limit: count(raw?.limit) || PAGE_SIZE,
    offset: count(raw?.offset),
    rows,
  };
}

/** The first row number on this page, from 1; 0 for an empty list. */
export function pageStart(page: CustomersPage): number {
  return page.rows.length === 0 ? 0 : page.offset + 1;
}

/** The last row number on this page; 0 for an empty list. */
export function pageEnd(page: CustomersPage): number {
  return page.rows.length === 0 ? 0 : page.offset + page.rows.length;
}

export function hasNext(page: CustomersPage): boolean {
  return page.offset + page.rows.length < page.total;
}

export function hasPrevious(page: CustomersPage): boolean {
  return page.offset > 0;
}
