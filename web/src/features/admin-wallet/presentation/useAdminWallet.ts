'use client';

import { useCallback, useEffect, useState } from 'react';
import { supabaseClient } from '@/lib/supabase';
import { createWalletRepository } from '../data/supabase-wallet-repository';
import { refusalOf, type WalletFailure } from '../domain/wallet';
import type { AdminWalletState } from './wallet-state';
import { useWithdrawals } from './useWithdrawals';
import type {
  CheckoutCap,
  ConfirmationText,
  InboundMessage,
  OrderMatch,
  WalletFailureFrom,
  WalletOutcome,
} from '../domain/wallet';

function requireClient() {
  if (!supabaseClient) throw new Error('unavailable');
  return supabaseClient;
}

/** All the logic; the view only renders this state. */
export function useAdminWallet(): AdminWalletState {
  const [rows, setRows] = useState<InboundMessage[]>([]);
  const [total, setTotal] = useState(0);
  const [cap, setCap] = useState<CheckoutCap | null>(null);
  const [capFailed, setCapFailed] = useState(false);
  const [matches, setMatches] = useState<OrderMatch[]>([]);
  const [sends, setSends] = useState<ConfirmationText[]>([]);
  const [sendsFailed, setSendsFailed] = useState(false);
  const [status, setStatus] = useState<'loading' | 'error' | 'ready'>('loading');
  const [failure, setFailure] = useState<WalletFailure | null>(null);
  const [failureDetail, setFailureDetail] = useState<string | null>(null);
  const [failureFrom, setFailureFrom] = useState<WalletFailureFrom | null>(null);
  const [busy, setBusy] = useState(false);
  const [loadingMore, setLoadingMore] = useState(false);
  const [outcome, setOutcome] = useState<WalletOutcome | null>(null);
  const [attaching, setAttaching] = useState<InboundMessage | null>(null);
  const [dismissing, setDismissing] = useState<InboundMessage | null>(null);

  const clear = () => {
    setFailure(null);
    setFailureDetail(null);
  };

  /** The page, the limits and the outbox, in one read of the screen. */
  const load = useCallback(async (which: WalletOutcome | null) => {
    setStatus('loading');
    clear();
    setFailureFrom(null);
    try {
      const repository = createWalletRepository(requireClient());
      const [page, limits, failed] = await Promise.all([
        repository.list(which, 0),
        repository.cap(),
        repository.confirmationTexts().catch(() => null),
      ]);
      setRows(page.rows);
      setTotal(page.total);
      setCap(limits.cap);
      setCapFailed(limits.failed);
      setSends(failed ?? []);
      setSendsFailed(failed === null);
      setStatus('ready');
    } catch (error) {
      const refusal = refusalOf(error);
      setFailure(refusal.key);
      setFailureDetail(refusal.detail);
      setFailureFrom('load');
      setStatus('error');
    }
  }, []);

  useEffect(() => {
    void load(outcome);
  }, [load, outcome]);

  const reload = useCallback(() => void load(outcome), [load, outcome]);

  // the withdrawals section reports through the same sentence the rest of the
  // page uses, and reloads the wallets when the money moved
  const withdrawals = useWithdrawals((key) => {
    setFailure(key);
    setFailureDetail(null);
    setFailureFrom('sent');
  }, reload);

  /**
   * The next page. Rows are ordered by the moment they arrived, so a message
   * that lands between two pages shifts the page under it: the same id can come
   * back twice, and it is dropped rather than shown twice.
   */
  const loadMore = useCallback(async () => {
    setLoadingMore(true);
    clear();
    try {
      const repository = createWalletRepository(requireClient());
      const page = await repository.list(outcome, rows.length);
      setRows((current) => {
        const seen = new Set(current.map((row) => row.id));
        return [...current, ...page.rows.filter((row) => !seen.has(row.id))];
      });
      setTotal(page.total);
    } catch (error) {
      const refusal = refusalOf(error);
      setFailure(refusal.key);
      setFailureDetail(refusal.detail);
      setFailureFrom('load');
    } finally {
      setLoadingMore(false);
    }
  }, [outcome, rows.length]);

  const findOrders = useCallback(async (query: string) => {
    setBusy(true);
    clear();
    try {
      const repository = createWalletRepository(requireClient());
      setMatches(await repository.findOrders(query));
    } catch (error) {
      const refusal = refusalOf(error);
      setFailure(refusal.key);
      setFailureDetail(refusal.detail);
      setFailureFrom('search');
    } finally {
      setBusy(false);
    }
  }, []);

  /** Opening the sheet asks the server which orders could be this payment. */
  const openAttach = useCallback(async (message: InboundMessage) => {
    setAttaching(message);
    setMatches([]);
    clear();
    setBusy(true);
    try {
      const repository = createWalletRepository(requireClient());
      setMatches(await repository.candidates(message.id));
    } catch (error) {
      const refusal = refusalOf(error);
      setFailure(refusal.key);
      setFailureDetail(refusal.detail);
      setFailureFrom('search');
    } finally {
      setBusy(false);
    }
  }, []);

  const attach = useCallback(
    async (messageId: string, orderId: string, amountPiasters: number | null = null) => {
      setBusy(true);
      clear();
      try {
        await createWalletRepository(requireClient()).attach(messageId, orderId, amountPiasters);
        setMatches([]);
        setAttaching(null);
        await load(outcome);
        return true;
      } catch (error) {
        const refusal = refusalOf(error);
        setFailure(refusal.key);
        setFailureDetail(refusal.detail);
        setFailureFrom('attach');
        return false;
      } finally {
        setBusy(false);
      }
    },
    [load, outcome],
  );

  const dismiss = useCallback(
    async (reason: string) => {
      if (!dismissing) return false;
      setBusy(true);
      clear();
      try {
        await createWalletRepository(requireClient()).dismiss(dismissing.id, reason);
        setDismissing(null);
        await load(outcome);
        return true;
      } catch (error) {
        const refusal = refusalOf(error);
        setFailure(refusal.key);
        setFailureDetail(refusal.detail);
        setFailureFrom('dismiss');
        return false;
      } finally {
        setBusy(false);
      }
    },
    [dismissing, load, outcome],
  );

  const restore = useCallback(
    async (messageId: string) => {
      setBusy(true);
      clear();
      try {
        await createWalletRepository(requireClient()).restore(messageId);
        await load(outcome);
        return true;
      } catch (error) {
        const refusal = refusalOf(error);
        setFailure(refusal.key);
        setFailureDetail(refusal.detail);
        setFailureFrom('restore');
        return false;
      } finally {
        setBusy(false);
      }
    },
    [load, outcome],
  );

  /**
   * Handing a refund back. The row is re-read afterwards rather than patched in
   * place: the date the server stamped is the record, and the row has to show
   * the server's date, not the one this screen happened to have.
   */
  const refundPaid = useCallback(
    async (messageId: string, claimId: string | null) => {
      setBusy(true);
      clear();
      try {
        await createWalletRepository(requireClient()).refundPaid(messageId, claimId);
        await load(outcome);
        return true;
      } catch (error) {
        const refusal = refusalOf(error);
        setFailure(refusal.key);
        setFailureDetail(refusal.detail);
        setFailureFrom('refundDone');
        return false;
      } finally {
        setBusy(false);
      }
    },
    [load, outcome],
  );

  const retrySend = useCallback(async (id: string) => {
    setBusy(true);
    clear();
    try {
      const repository = createWalletRepository(requireClient());
      await repository.retrySend(id);
      setSends(await repository.confirmationTexts());
      setSendsFailed(false);
      return true;
    } catch (error) {
      const refusal = refusalOf(error);
      setFailure(refusal.key);
      setFailureDetail(refusal.detail);
      setFailureFrom('retry');
      return false;
    } finally {
      setBusy(false);
    }
  }, []);

  return {
    status,
    rows,
    total,
    loadingMore,
    cap,
    capFailed,
    matches,
    outcome,
    setOutcome,
    failure,
    failureDetail,
    failureFrom,
    busy: busy || withdrawals.busy,
    reload,
    loadMore: () => void loadMore(),
    findOrders,
    clearMatches: () => setMatches([]),
    attach,
    attaching,
    openAttach: (message) => void openAttach(message),
    closeAttach: () => {
      setAttaching(null);
      setMatches([]);
    },
    dismissing,
    openDismiss: (message) => {
      clear();
      setDismissing(message);
    },
    closeDismiss: () => setDismissing(null),
    dismiss,
    restore,
    refundPaid,
    withdrawals: withdrawals.withdrawals,
    withdrawalsFailed: withdrawals.withdrawalsFailed,
    withdrawalsView: withdrawals.view,
    setWithdrawalsView: withdrawals.setView,
    withdrawalsHistory: withdrawals.history,
    withdrawalsHistoryFailed: withdrawals.historyFailed,
    withdrawalsHistoryLoading: withdrawals.historyLoading && !withdrawals.historyLoaded,
    withdrawalsHistoryTotal: withdrawals.historyTotal,
    markWithdrawalSent: withdrawals.markWithdrawalSent,
    cancelWithdrawal: withdrawals.cancelWithdrawal,
    sends,
    sendsFailed,
    retrySend,
  };
}
