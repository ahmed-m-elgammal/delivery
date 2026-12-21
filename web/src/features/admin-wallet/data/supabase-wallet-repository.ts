import type { SupabaseClient } from '@supabase/supabase-js';
import { parseWithdrawalPage, type WithdrawalPage } from '../domain/withdrawals.ts';
import {
  parseCheckoutCap,
  parseConfirmationTexts,
  parseLedgerPage,
  parseOrderMatches,
  WalletRefusalError,
  walletRefusalFor,
  type CheckoutCap,
  type ConfirmationText,
  type DeliveryReport,
  type LedgerPage,
  type OrderMatch,
  type WalletOutcome,
} from '../domain/wallet.ts';

/**
 * What the phone's delivery reports said about a set of texts.
 *
 * Its own read, because the columns arrive with a later migration: a database
 * that has not got them answers 42703, and that is not a failure - it is no
 * report, which the screen draws as "sent, not confirmed" rather than delivered.
 */
async function deliveryReports(
  client: SupabaseClient,
  ids: string[],
): Promise<Record<string, DeliveryReport>> {
  if (ids.length === 0) return {};
  const { data, error } = await client
    .from('wallet_payment_sms')
    .select('id, delivery_state, delivered_at')
    .in('id', ids);
  if (error) {
    if ((error as { code?: string }).code === '42703') return {};
    throw new WalletRefusalError(walletRefusalFor(error));
  }
  const out: Record<string, DeliveryReport> = {};
  for (const row of (data ?? []) as Array<{ id?: unknown; delivery_state?: unknown; delivered_at?: unknown }>) {
    if (typeof row.id !== 'string') continue;
    out[row.id] = {
      state: typeof row.delivery_state === 'string' ? row.delivery_state : null,
      at: typeof row.delivered_at === 'string' ? row.delivered_at : null,
    };
  }
  return out;
}

/** One page of the ledger. The server caps a page at 300; 100 is a screenful. */
export const LEDGER_PAGE = 100;

/**
 * What reading the limits produced. `failed` is the whole point of the pair: a
 * strip that draws nothing because the call failed looks exactly like a strip
 * that draws nothing because there is no limit, and an admin who cannot tell
 * those apart cannot tell whether customers can pay (finding 5).
 */
export interface CapRead {
  cap: CheckoutCap | null;
  failed: boolean;
}

/** One RPC per action, on the admin's own session. The server decides who may. */
export function createWalletRepository(client: SupabaseClient) {
  return {
    /** One page of the ledger, narrowed to an outcome when asked. */
    async list(outcome: WalletOutcome | null, offset = 0): Promise<LedgerPage> {
      const { data, error } = await client.rpc('admin_wallet_inbound', {
        p_outcome: outcome,
        p_limit: LEDGER_PAGE,
        p_template: null,
        p_offset: offset,
      });
      if (error) throw new WalletRefusalError(walletRefusalFor(error));
      return parseLedgerPage(data);
    },
    /**
     * What customers are waiting on: the balance withdrawals still open (0284).
     * The default call is the waiting list - p_open_only true - because that is
     * the list with a clock running against it. `openOnly: false` is the record
     * of what has already been dealt with, which is the same call and the same
     * rows: there is no second list on the server to disagree with this one.
     */
    async withdrawals(openOnly = true): Promise<WithdrawalPage> {
      const { data, error } = await client.rpc('admin_balance_withdrawals', {
        p_limit: 100,
        p_open_only: openOnly,
      });
      if (error) throw new WalletRefusalError(walletRefusalFor(error));
      return parseWithdrawalPage(data);
    },
    /**
     * The admin's name for a set of ids. The withdrawal record keeps the id of
     * the admin who sent the money, which is the right record and a useless
     * thing to print: this is what turns it into the name the screen shows.
     */
    async names(ids: string[]): Promise<Record<string, string>> {
      const unique = [...new Set(ids.filter((id) => id !== ''))];
      if (unique.length === 0) return {};
      const { data, error } = await client
        .from('users')
        .select('id, display_name')
        .in('id', unique);
      if (error) throw new WalletRefusalError(walletRefusalFor(error));
      const out: Record<string, string> = {};
      for (const row of (data ?? []) as Array<{ id?: unknown; display_name?: unknown }>) {
        if (typeof row.id === 'string' && typeof row.display_name === 'string' && row.display_name !== '') {
          out[row.id] = row.display_name;
        }
      }
      return out;
    },
    /** The money has gone out. The server answers "already" on a second click. */
    async markWithdrawalSent(id: string): Promise<void> {
      const { error } = await client.rpc('admin_balance_withdrawal_sent', {
        p_id: id,
        p_note: null,
      });
      if (error) throw new WalletRefusalError(walletRefusalFor(error));
    },
    /** It cannot be sent: the reason is required, and the money goes back. */
    async cancelWithdrawal(id: string, reason: string): Promise<void> {
      const { error } = await client.rpc('admin_balance_withdrawal_cancel', {
        p_id: id,
        p_reason: reason,
      });
      if (error) throw new WalletRefusalError(walletRefusalFor(error));
    },
    /**
     * The money went back to the customer's balance. Two records can owe a
     * refund (0260, 0262) and each has its own admin call, so the row says which
     * one it is: the claim behind a payment whose order died, or the message
     * itself when the money never had an order. The server refuses a second
     * hand-back with "nothing is owed", and answers the first one with ok.
     */
    async refundPaid(messageId: string, claimId: string | null): Promise<void> {
      const { error } =
        claimId === null
          ? await client.rpc('admin_wallet_message_refund_done', {
              p_message_id: messageId,
              p_note: null,
            })
          : await client.rpc('admin_wallet_refund_done', { p_claim_id: claimId, p_note: null });
      if (error) throw new WalletRefusalError(walletRefusalFor(error));
    },
    /** The same read checkout uses, with no amount: what is left in each wallet. */
    async cap(): Promise<CapRead> {
      const { data, error } = await client.rpc('wallet_checkout_status', { p_amount: null });
      if (error) return { cap: null, failed: true };
      const cap = parseCheckoutCap(data);
      // an answer this screen cannot read is the same problem as no answer: it
      // must never draw as "no limit"
      return cap === null ? { cap: null, failed: true } : { cap, failed: false };
    },
    /** The orders a message could be paying, for the attach sheet (0252). */
    async candidates(messageId: string): Promise<OrderMatch[]> {
      const { data, error } = await client.rpc('admin_wallet_order_candidates', {
        p_message_id: messageId,
        p_limit: 8,
      });
      if (error) throw new WalletRefusalError(walletRefusalFor(error));
      return parseOrderMatches(data);
    },
    /** A search by order code, customer name or phone, for the rest. */
    async findOrders(query: string): Promise<OrderMatch[]> {
      const { data, error } = await client.rpc('admin_orders_search', {
        p_query: query || null,
        p_size: 10,
      });
      if (error) throw new WalletRefusalError(walletRefusalFor(error));
      return parseOrderMatches(data);
    },
    /**
     * `amountPiasters` is what the admin says the transfer was for, and it is
     * only needed when the parser read no amount: 0270 refuses to settle an
     * order at its own total from a message nobody could read.
     */
    async attach(
      messageId: string,
      orderId: string,
      amountPiasters: number | null = null,
    ): Promise<void> {
      const { error } = await client.rpc('admin_attach_wallet_message', {
        p_message_id: messageId,
        p_order_id: orderId,
        p_amount: amountPiasters,
      });
      if (error) throw new WalletRefusalError(walletRefusalFor(error));
    },
    async dismiss(messageId: string, reason: string): Promise<void> {
      const { error } = await client.rpc('admin_dismiss_wallet_message', {
        p_message_id: messageId,
        p_reason: reason,
      });
      if (error) throw new WalletRefusalError(walletRefusalFor(error));
    },
    /** Puts a message an admin dismissed by mistake back in the queue (0252). */
    async restore(messageId: string): Promise<void> {
      const { error } = await client.rpc('admin_restore_wallet_message', {
        p_message_id: messageId,
      });
      if (error) throw new WalletRefusalError(walletRefusalFor(error));
    },
    /**
     * The confirmation messages that gave up (0244). Read straight from the
     * outbox, which the admin read policy already covers: there is nothing to
     * compute, and a call that only returns rows would be a copy of the table.
     */
    async confirmationTexts(): Promise<ConfirmationText[]> {
      const { data, error } = await client
        .from('wallet_payment_sms')
        .select('id, order_code, phone, amount_piasters, attempts, last_error, created_at, state')
        .order('created_at', { ascending: false })
        .limit(50);
      if (error) throw new WalletRefusalError(walletRefusalFor(error));
      const ids = ((data ?? []) as Array<{ id?: unknown }>)
        .map((row) => row.id)
        .filter((id): id is string => typeof id === 'string');
      return parseConfirmationTexts(data, await deliveryReports(client, ids));
    },
    /** Puts one of them back in the outbox and runs the sweep once (0252). */
    async retrySend(id: string): Promise<void> {
      const { error } = await client.rpc('admin_retry_wallet_sms', { p_id: id });
      if (error) throw new WalletRefusalError(walletRefusalFor(error));
    },
  };
}
