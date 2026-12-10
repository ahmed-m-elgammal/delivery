// The ledger rows an order writes, read with an admin token.
//
// The money screen and the settlement math live on these rows, so the suite
// checks the rows themselves rather than what a screen says about them.
import { table, errorText } from './api';

export interface LedgerRow {
  entry_type: string;
  account_type: string;
  account_id: string;
  amount: number;
  order_id: string | null;
}

export async function ledgerRowsForOrder(orderId: string, adminToken: string): Promise<LedgerRow[]> {
  const result = await table(
    'ledger_entries',
    `select=entry_type,account_type,account_id,amount,order_id&order_id=eq.${orderId}&order=entry_type`,
    adminToken,
  );
  if (result.status !== 200) throw new Error(`ledger_entries unreadable: ${result.status} ${errorText(result)}`);
  return (Array.isArray(result.data) ? result.data : []) as LedgerRow[];
}

/** An account's balance the way the server computes it: the sum of its entries. */
export async function ledgerBalance(
  accountType: 'vendor' | 'rider',
  accountId: string,
  adminToken: string,
): Promise<number> {
  const result = await table(
    'ledger_entries',
    `select=amount&account_type=eq.${accountType}&account_id=eq.${accountId}`,
    adminToken,
  );
  if (result.status !== 200) throw new Error(`ledger_entries unreadable: ${result.status} ${errorText(result)}`);
  const rows = (Array.isArray(result.data) ? result.data : []) as { amount: number }[];
  return rows.reduce((sum, row) => sum + Number(row.amount), 0);
}
