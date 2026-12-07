import type { SupabaseClient } from '@supabase/supabase-js';
import { fail } from '../../admin-money/domain/money-error.ts';
import {
  parseAccount,
  parseEntry,
  type AccountRow,
  type AccountStatement,
  type AccountType,
  type EntryRow,
  type PayoutMethod,
  type SettlementAccount,
} from '../domain/settlements.ts';

export interface SettlementsRepository {
  accounts(type: AccountType): Promise<SettlementAccount[]>;
  statement(
    type: AccountType,
    accountId: string,
    limit: number,
    before: number | null,
    from?: string | null,
    to?: string | null,
  ): Promise<AccountStatement>;
  settle(type: AccountType, accountId: string, piasters: number, note: string): Promise<void>;
  payout(accountId: string, piasters: number, method: PayoutMethod, note: string): Promise<void>;
}

/** Admin-only server functions; the server checks the balance and writes the ledger. */
export function createSupabaseSettlementsRepository(client: SupabaseClient): SettlementsRepository {
  return {
    async accounts(type) {
      const { data, error } = await client.rpc('admin_settlement_accounts', { p_type: type });
      if (error) fail(error);
      return ((data ?? []) as AccountRow[]).map(parseAccount);
    },
    async statement(type, accountId, limit, before, from = null, to = null) {
      const { data, error } = await client.rpc('admin_ledger_statement', {
        p_type: type,
        p_account: accountId,
        p_limit: limit,
        p_before: before,
        // 0140: a Cairo day or range. The balance it answers with stays all-time.
        p_from: from,
        p_to: to,
      });
      if (error) fail(error);
      const body = (data ?? {}) as {
        balance?: number | string;
        movement?: number | string | null;
        has_more?: boolean;
        rows?: EntryRow[];
      };
      return {
        balancePiasters: Number(body.balance ?? 0),
        movementPiasters: body.movement === null || body.movement === undefined ? null : Number(body.movement),
        hasMore: body.has_more === true,
        rows: (body.rows ?? []).map(parseEntry),
      };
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
    // 0103: the other direction, for a rider the company owes. The server holds
    // the balance check and the method vocabulary; this only names them.
    async payout(accountId, piasters, method, note) {
      const { error } = await client.rpc('admin_payout', {
        p_account: accountId,
        p_amount: piasters,
        p_method: method,
        p_note: note || null,
      });
      if (error) fail(error);
    },
  };
}
