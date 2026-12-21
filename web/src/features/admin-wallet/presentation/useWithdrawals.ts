'use client';

// The withdrawals half of the wallet page: who is waiting for his money back.
//
// The waiting list is the one with a clock running against it, so it is read on
// every page load and it is the only list this hook holds. Its read fails on its
// own: a failed call must not draw as an empty list, because an empty list reads
// as "nobody is waiting" and that is the one thing this screen must never say
// when it could not ask.
import { useCallback, useEffect, useState } from 'react';
import { supabaseClient } from '@/lib/supabase';
import { createWalletRepository } from '../data/supabase-wallet-repository';
import type { WithdrawalRequest } from '../domain/withdrawals';
import { refusalOf, type WalletFailure } from '../domain/wallet';

function requireClient() {
  if (!supabaseClient) throw new Error('unavailable');
  return supabaseClient;
}

export interface WithdrawalsState {
  /** the customers waiting now, oldest first */
  withdrawals: WithdrawalRequest[];
  /** the waiting read failed: a different thing from nobody waiting */
  withdrawalsFailed: boolean;
  busy: boolean;
  markWithdrawalSent: (id: string) => Promise<boolean>;
  cancelWithdrawal: (id: string, reason: string) => Promise<boolean>;
}

/**
 * `onFailure` puts a refusal where the screen already draws one, and
 * `onChanged` says the customer's balance moved, so the page re-reads what it
 * shows about the wallets.
 */
export function useWithdrawals(
  onFailure: (key: WalletFailure) => void,
  onChanged: () => void,
): WithdrawalsState {
  const [withdrawals, setWithdrawals] = useState<WithdrawalRequest[]>([]);
  const [withdrawalsFailed, setWithdrawalsFailed] = useState(false);
  const [busy, setBusy] = useState(false);

  /** The waiting list: read on every load, because it is the one with a clock. */
  const loadWaiting = useCallback(async () => {
    try {
      setWithdrawals(await createWalletRepository(requireClient()).withdrawals());
      setWithdrawalsFailed(false);
    } catch {
      // its own catch, so a failed read is a sentence on the screen and not an
      // empty list that reads as "nobody is waiting"
      setWithdrawals([]);
      setWithdrawalsFailed(true);
    }
  }, []);

  useEffect(() => {
    void loadWaiting();
  }, [loadWaiting]);

  const markWithdrawalSent = useCallback(
    async (id: string) => {
      setBusy(true);
      try {
        await createWalletRepository(requireClient()).markWithdrawalSent(id);
        await loadWaiting();
        onChanged();
        return true;
      } catch (error) {
        onFailure(refusalOf(error).key);
        return false;
      } finally {
        setBusy(false);
      }
    },
    [loadWaiting, onChanged, onFailure],
  );

  const cancelWithdrawal = useCallback(
    async (id: string, reason: string) => {
      setBusy(true);
      try {
        await createWalletRepository(requireClient()).cancelWithdrawal(id, reason);
        await loadWaiting();
        onChanged();
        return true;
      } catch (error) {
        onFailure(refusalOf(error).key);
        return false;
      } finally {
        setBusy(false);
      }
    },
    [loadWaiting, onChanged, onFailure],
  );

  return {
    withdrawals,
    withdrawalsFailed,
    busy,
    markWithdrawalSent,
    cancelWithdrawal,
  };
}
