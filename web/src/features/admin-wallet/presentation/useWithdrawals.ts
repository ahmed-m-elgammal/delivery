'use client';

// The withdrawals half of the wallet page: who is waiting for his money back,
// and what has already been dealt with.
//
// Two reads, not one. The waiting list is the one with a clock running against it
// and it is what the screen opens on. The record of what was sent or refused is
// asked for only when an admin asks to see it: it grows without bound, nobody
// works from it, and reading it on every page load would make the one list that
// matters slower for no one's benefit.
//
// Each read fails on its own. A history that could not be read must not draw as
// an empty history, and must never take the waiting list down with it: the list
// of people owed money is the reason the screen exists.
import { useCallback, useEffect, useState } from 'react';
import { supabaseClient } from '@/lib/supabase';
import { createWalletRepository } from '../data/supabase-wallet-repository';
import type { WithdrawalRequest } from '../domain/withdrawals';
import { refusalOf, type WalletFailure } from '../domain/wallet';

/** Which of the two lists the section is showing. */
export type WithdrawalView = 'waiting' | 'history';

function requireClient() {
  if (!supabaseClient) throw new Error('unavailable');
  return supabaseClient;
}

export interface WithdrawalsState {
  view: WithdrawalView;
  setView: (view: WithdrawalView) => void;
  /** the customers waiting now, oldest first */
  withdrawals: WithdrawalRequest[];
  /** the waiting read failed: a different thing from nobody waiting */
  withdrawalsFailed: boolean;
  /** what has already been sent or refused */
  history: WithdrawalRequest[];
  historyFailed: boolean;
  /** the history has been asked for at least once */
  historyLoaded: boolean;
  /**
   * The first record read is still in flight. Until it answers the list is
   * unknown, which is not the same as empty and must not draw as empty.
   */
  historyLoading: boolean;
  /** the server's count of what has been dealt with, when it sends one */
  historyTotal: number | null;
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
  const [view, setView] = useState<WithdrawalView>('waiting');
  const [withdrawals, setWithdrawals] = useState<WithdrawalRequest[]>([]);
  const [withdrawalsFailed, setWithdrawalsFailed] = useState(false);
  const [history, setHistory] = useState<WithdrawalRequest[]>([]);
  const [historyFailed, setHistoryFailed] = useState(false);
  const [historyLoaded, setHistoryLoaded] = useState(false);
  const [historyLoading, setHistoryLoading] = useState(false);
  const [historyTotal, setHistoryTotal] = useState<number | null>(null);
  const [busy, setBusy] = useState(false);

  /** The waiting list: read on every load, because it is the one with a clock. */
  const loadWaiting = useCallback(async () => {
    try {
      const page = await createWalletRepository(requireClient()).withdrawals();
      setWithdrawals(page.rows);
      setWithdrawalsFailed(false);
    } catch {
      // its own catch, so a failed read is a sentence on the screen and not an
      // empty list that reads as "nobody is waiting"
      setWithdrawals([]);
      setWithdrawalsFailed(true);
    }
  }, []);

  /**
   * The record. The server keeps the id of the admin who sent the money; the
   * name is read from it here, and a name read that fails leaves the row in the
   * list with the name unknown rather than losing what the row does say.
   */
  const loadHistory = useCallback(async () => {
    setHistoryLoading(true);
    try {
      const repository = createWalletRepository(requireClient());
      const { rows, total } = await repository.withdrawals(false);
      setHistoryTotal(total);
      const names = await repository
        .names(rows.map((row) => row.sentBy ?? ''))
        .catch(() => ({}) as Record<string, string>);
      setHistory(
        rows.map((row) => ({
          ...row,
          sentByName: row.sentBy === null ? null : (names[row.sentBy] ?? null),
        })),
      );
      setHistoryFailed(false);
    } catch {
      setHistory([]);
      setHistoryFailed(true);
    } finally {
      setHistoryLoaded(true);
      setHistoryLoading(false);
    }
  }, []);

  useEffect(() => {
    void loadWaiting();
  }, [loadWaiting]);

  // the record is read the first time it is asked for, and again on every visit
  // after an action that could have moved a row into it
  useEffect(() => {
    if (view === 'history') void loadHistory();
  }, [view, loadHistory]);

  const markWithdrawalSent = useCallback(
    async (id: string) => {
      setBusy(true);
      try {
        await createWalletRepository(requireClient()).markWithdrawalSent(id);
        await loadWaiting();
        if (historyLoaded) await loadHistory();
        onChanged();
        return true;
      } catch (error) {
        onFailure(refusalOf(error).key);
        return false;
      } finally {
        setBusy(false);
      }
    },
    [historyLoaded, loadHistory, loadWaiting, onChanged, onFailure],
  );

  const cancelWithdrawal = useCallback(
    async (id: string, reason: string) => {
      setBusy(true);
      try {
        await createWalletRepository(requireClient()).cancelWithdrawal(id, reason);
        await loadWaiting();
        if (historyLoaded) await loadHistory();
        onChanged();
        return true;
      } catch (error) {
        onFailure(refusalOf(error).key);
        return false;
      } finally {
        setBusy(false);
      }
    },
    [historyLoaded, loadHistory, loadWaiting, onChanged, onFailure],
  );

  return {
    view,
    setView,
    withdrawals,
    withdrawalsFailed,
    history,
    historyFailed,
    historyLoaded,
    historyLoading,
    historyTotal,
    busy,
    markWithdrawalSent,
    cancelWithdrawal,
  };
}
