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
  type ShiftSettleResult,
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
  /** 0237: settle the shift the row carries. The server works the amount out of
   *  that shift's own ledger rows, so nothing here names a figure. */
  settleShift(shiftId: string, method: PayoutMethod, note: string): Promise<ShiftSettleResult>;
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
        // 0139: a Cairo day or range. The balance it answers with stays all-time.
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
    // 0237: one closed shift, at the figure its own rows come to. The direction
    // is the server's too - a period the company owes on pays out - so the
    // method only matters when it does, and the answer says which way it went.
    async settleShift(shiftId, method, note) {
      const { data, error } = await client.rpc('admin_settle_shift', {
        p_shift: shiftId,
        p_method: method,
        p_note: note || null,
      });
      if (error) fail(error);
      const body = (data ?? {}) as {
        settlement_id?: string;
        direction?: string;
        amount?: number | string;
      };
      return {
        settlementId: String(body.settlement_id ?? ''),
        direction: body.direction === 'out' ? 'out' : 'in',
        amountPiasters: Number(body.amount ?? 0),
      };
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
