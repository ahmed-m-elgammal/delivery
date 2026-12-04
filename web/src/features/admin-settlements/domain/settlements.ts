// Cash settlement (cash only, integer piasters, maths on the server).
// A rider's balance is the cash the rider still owes Marketak. A vendor's
// balance is the food money Marketak still owes the vendor. A settlement is
// the only thing that lowers it, and it can never be more than the balance.
export type AccountType = 'rider' | 'vendor';
export const ACCOUNT_TYPES: AccountType[] = ['rider', 'vendor'];

export interface SettlementAccount {
  accountId: string;
  nameAr: string;
  nameEn: string;
  balancePiasters: number;
  lastSettledAt: string | null;
}

export interface StatementEntry {
  id: number;
  entryType: string;
  amountPiasters: number;
  note: string;
  at: string;
  orderCode: string | null;
}

export interface AccountStatement {
  balancePiasters: number;
  rows: StatementEntry[];
}

export const STATEMENT_PAGE_SIZE = 20;

export interface AccountRow {
  account_id: string;
  name: { ar?: unknown; en?: unknown } | null;
  balance: number | string | null;
  last_settled_at: string | null;
}

export interface EntryRow {
  id: number | string;
  entry_type: string;
  amount: number | string;
  note: string | null;
  created_at: string;
  order_code: string | null;
}

const str = (value: unknown): string => (typeof value === 'string' ? value.trim() : '');
const whole = (value: number | string | null | undefined): number => {
  const n = Number(value ?? 0);
  return Number.isFinite(n) ? Math.round(n) : 0;
};

export function parseAccount(row: AccountRow): SettlementAccount {
  return {
    accountId: row.account_id,
    nameAr: str(row.name?.ar) || str(row.name?.en),
    nameEn: str(row.name?.en) || str(row.name?.ar),
    balancePiasters: whole(row.balance),
    lastSettledAt: row.last_settled_at,
  };
}

export function parseEntry(row: EntryRow): StatementEntry {
  return {
    id: Number(row.id),
    entryType: row.entry_type,
    amountPiasters: whole(row.amount),
    note: str(row.note),
    at: row.created_at,
    orderCode: row.order_code,
  };
}

/** Accounts that still have money to settle come first, then the rest by name. */
export function sortAccounts(accounts: SettlementAccount[]): SettlementAccount[] {
  return [...accounts].sort(
    (a, b) => b.balancePiasters - a.balancePiasters || a.nameEn.localeCompare(b.nameEn),
  );
}

/** What is still to settle across the list (balances above zero only). */
export function totalOutstanding(accounts: SettlementAccount[]): number {
  return accounts.reduce((total, account) => total + Math.max(0, account.balancePiasters), 0);
}

/** Why a typed amount cannot be sent yet, or null when it can. Final say stays with the server. */
export function amountProblem(piasters: number | null, balance: number): 'invalid' | 'exceeds' | null {
  if (piasters === null) return 'invalid';
  return piasters > balance ? 'exceeds' : null;
}
