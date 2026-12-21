'use client';

import { useCallback, useEffect, useState } from 'react';
import { supabaseClient } from '@/lib/supabase';
import { createWalletRepository } from '../data/supabase-wallet-repository';
import type {
  CheckoutCap,
  InboundMessage,
  OrderMatch,
  WalletFailure,
  WalletFailureFrom,
  WalletOutcome,
} from '../domain/wallet';

export interface AdminWalletState {
  status: 'loading' | 'error' | 'ready';
  rows: InboundMessage[];
  /** what is left in each wallet, for the strip above the ledger */
  cap: CheckoutCap | null;
  matches: OrderMatch[];
  /** the outcome the list is narrowed to, or null for all of them */
  outcome: WalletOutcome | null;
  setOutcome: (outcome: WalletOutcome | null) => void;
  failure: WalletFailure | null;
  failureFrom: WalletFailureFrom | null;
  busy: boolean;
  reload: () => void;
  findOrders: (query: string) => Promise<void>;
  clearMatches: () => void;
  attach: (messageId: string, orderId: string) => Promise<boolean>;
  dismiss: (messageId: string, reason: string) => Promise<boolean>;
}

function requireClient() {
  if (!supabaseClient) throw new Error('unavailable');
  return supabaseClient;
}

/** All the logic; the view only renders this state. */
export function useAdminWallet(): AdminWalletState {
  const [rows, setRows] = useState<InboundMessage[]>([]);
  const [cap, setCap] = useState<CheckoutCap | null>(null);
  const [matches, setMatches] = useState<OrderMatch[]>([]);
  const [status, setStatus] = useState<'loading' | 'error' | 'ready'>('loading');
  const [failure, setFailure] = useState<WalletFailure | null>(null);
  const [failureFrom, setFailureFrom] = useState<WalletFailureFrom | null>(null);
  const [busy, setBusy] = useState(false);
  const [outcome, setOutcome] = useState<WalletOutcome | null>(null);

  const load = useCallback(async () => {
    setStatus('loading');
    setFailure(null);
    setFailureFrom(null);
    try {
      const repository = createWalletRepository(requireClient());
      const [rows, capStatus] = await Promise.all([repository.list(outcome), repository.cap()]);
      setRows(rows);
      setCap(capStatus);
      setStatus('ready');
    } catch (error) {
      setFailure((error as Error).message as WalletFailure);
      setFailureFrom('load');
      setStatus('error');
    }
  }, [outcome]);

  useEffect(() => {
    void load();
  }, [load]);

  const findOrders = useCallback(async (query: string) => {
    setBusy(true);
    setFailure(null);
    try {
      const repository = createWalletRepository(requireClient());
      setMatches(await repository.findOrders(query));
    } catch (error) {
      setFailure((error as Error).message as WalletFailure);
      setFailureFrom('search');
    } finally {
      setBusy(false);
    }
  }, []);

  const attach = useCallback(
    async (messageId: string, orderId: string) => {
      setBusy(true);
      setFailure(null);
      try {
        await createWalletRepository(requireClient()).attach(messageId, orderId);
        setMatches([]);
        await load();
        return true;
      } catch (error) {
        setFailure((error as Error).message as WalletFailure);
        setFailureFrom('attach');
        return false;
      } finally {
        setBusy(false);
      }
    },
    [load],
  );

  const dismiss = useCallback(
    async (messageId: string, reason: string) => {
      setBusy(true);
      setFailure(null);
      try {
        await createWalletRepository(requireClient()).dismiss(messageId, reason);
        await load();
        return true;
      } catch (error) {
        setFailure((error as Error).message as WalletFailure);
        setFailureFrom('dismiss');
        return false;
      } finally {
        setBusy(false);
      }
    },
    [load],
  );

  return {
    status,
    rows,
    cap,
    outcome,
    setOutcome,
    matches,
    failure,
    failureFrom,
    busy,
    reload: () => void load(),
    findOrders,
    clearMatches: () => setMatches([]),
    attach,
    dismiss,
  };
}
