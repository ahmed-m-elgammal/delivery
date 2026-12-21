import type { SupabaseClient } from '@supabase/supabase-js';
import {
  parseCheckoutCap,
  parseInboundList,
  parseOrderMatches,
  walletFailureFor,
  type CheckoutCap,
  type InboundMessage,
  type OrderMatch,
  type WalletOutcome,
} from '../domain/wallet.ts';

/** One RPC per action, on the admin's own session. The server decides who may. */
export function createWalletRepository(client: SupabaseClient) {
  return {
    /** One page of the transaction list, narrowed to an outcome when asked. */
    async list(outcome: WalletOutcome | null): Promise<InboundMessage[]> {
      const { data, error } = await client.rpc('admin_wallet_inbound', {
        p_outcome: outcome,
        p_limit: 100,
        p_template: null,
      });
      if (error) throw new Error(walletFailureFor(error));
      return parseInboundList(data);
    },
    /** The same read checkout uses, with no amount: what is left in each wallet. */
    async cap(): Promise<CheckoutCap | null> {
      const { data, error } = await client.rpc('wallet_checkout_status', { p_amount: null });
      if (error) return null;
      return parseCheckoutCap(data);
    },
    async findOrders(query: string): Promise<OrderMatch[]> {
      const { data, error } = await client.rpc('admin_orders_search', {
        p_query: query || null,
        p_size: 10,
      });
      if (error) throw new Error(walletFailureFor(error));
      return parseOrderMatches(data);
    },
    async attach(messageId: string, orderId: string): Promise<void> {
      const { error } = await client.rpc('admin_attach_wallet_message', {
        p_message_id: messageId,
        p_order_id: orderId,
      });
      if (error) throw new Error(walletFailureFor(error));
    },
    async dismiss(messageId: string, reason: string): Promise<void> {
      const { error } = await client.rpc('admin_dismiss_wallet_message', {
        p_message_id: messageId,
        p_reason: reason,
      });
      if (error) throw new Error(walletFailureFor(error));
    },
  };
}
