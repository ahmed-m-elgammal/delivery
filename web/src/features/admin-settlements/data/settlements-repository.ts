import type { SupabaseClient } from '@supabase/supabase-js';
import { fail } from '../../admin-money/domain/money-error.ts';
import {
  parseAccount,
  parseEntry,
  type AccountRow,
  type AccountStatement,
  type AccountType,
  type EntryRow,
  type SettlementAccount,
} from '../domain/settlements.ts';

export interface SettlementsRepository {
  accounts(type: AccountType): Promise<SettlementAccount[]>;
  statement(type: AccountType, accountId: string, limit: number, before: number | null): Promise<AccountStatement>;
  settle(type: AccountType, accountId: string, piasters: number, note: string): Promise<void>;
}

/** Admin-only server functions; the server checks the balance and writes the ledger. */
export function createSupabaseSettlementsRepository(client: SupabaseClient): SettlementsRepository {
  return {
    async accounts(type) {
      const { data, error } = await client.rpc('admin_settlement_accounts', { p_type: type });
      if (error) fail(error);
      return ((data ?? []) as AccountRow[]).map(parseAccount);
    },
    async statement(type, accountId, limit, before) {
      const { data, error } = await client.rpc('admin_ledger_statement', {
        p_type: type,
        p_account: accountId,
        p_limit: limit,
        p_before: before,
      });
      if (error) fail(error);
      const body = (data ?? {}) as { balance?: number | string; rows?: EntryRow[] };
      return { balancePiasters: Number(body.balance ?? 0), rows: (body.rows ?? []).map(parseEntry) };
    },
    async settle(type, accountId, piasters, note) {
      const { error } = await client.rpc('admin_settle', {
        p_type: type,
        p_account: accountId,
        p_amount: piasters,
        p_note: note || null,
      });
      if (error) fail(error);
    },
  };
}

/** Demo build, no backend: nothing to settle. */
export const emptySettlementsRepository: SettlementsRepository = {
  async accounts() {
    return [];
  },
  async statement() {
    return { balancePiasters: 0, rows: [] };
  },
  async settle() {},
};
