'use client';

import { useCallback, useEffect, useState } from 'react';
import { supabaseClient } from '@/lib/supabase';
import { createWalletRepository, LEDGER_PAGE } from '../data/supabase-wallet-repository';
import { refusalOf } from '../domain/wallet';
import type {
  CheckoutCap,
  ConfirmationText,
  InboundMessage,
  OrderMatch,
  WalletFailure,
  WalletFailureFrom,
  WalletOutcome,
} from '../domain/wallet';

export interface AdminWalletState {
  status: 'loading' | 'error' | 'ready';
  rows: InboundMessage[];
  /** Every message the filter matched, not just the page on screen. */
  total: number;
  loadingMore: boolean;
  /** what is left in each wallet, for the strip above the ledger */
  cap: CheckoutCap | null;
  /** the strip could not be read: a different thing from "no limit" */
  capFailed: boolean;
  matches: OrderMatch[];
  /** the outcome the list is narrowed to, or null for all of them */
  outcome: WalletOutcome | null;
  setOutcome: (outcome: WalletOutcome | null) => void;
  failure: WalletFailure | null;
  /** the date the server named in the refusal, when it named one */
  failureDetail: string | null;
  failureFrom: WalletFailureFrom | null;
  busy: boolean;
  reload: () => void;
  loadMore: () => void;
  findOrders: (query: string) => Promise<void>;
  clearMatches: () => void;
  attach: (messageId: string, orderId: string, amountPiasters?: number | null) => Promise<boolean>;
  /** the message whose attach sheet is open, or null */
  attaching: InboundMessage | null;
  openAttach: (message: InboundMessage) => void;
  closeAttach: () => void;
  /** the message whose dismissal is being confirmed, or null */
  dismissing: InboundMessage | null;
  openDismiss: (message: InboundMessage) => void;
  closeDismiss: () => void;
  dismiss: (reason: string) => Promise<boolean>;
  restore: (messageId: string) => Promise<boolean>;
  /** every confirmation text and what its delivery report said, newest first */
  sends: ConfirmationText[];
  sendsFailed: boolean;
  retrySend: (id: string) => Promise<boolean>;
}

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

  /** The page, the limits and the outbox, in one read of the screen. */
  const load = useCallback(async (which: WalletOutcome | null) => {
    setStatus('loading');
    setFailure(null);
    setFailureDetail(null);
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

  /**
   * The next page. Rows are ordered by the moment they arrived, so a message
   * that lands between two pages shifts the page under it: the same id can come
   * back twice, and it is dropped rather than shown twice.
   */
  const loadMore = useCallback(async () => {
    setLoadingMore(true);
    setFailure(null);
    setFailureDetail(null);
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
    setFailure(null);
    setFailureDetail(null);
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
    setFailure(null);
    setFailureDetail(null);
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
      setFailure(null);
    setFailureDetail(null);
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
      setFailure(null);
    setFailureDetail(null);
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
      setFailure(null);
    setFailureDetail(null);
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

  const retrySend = useCallback(async (id: string) => {
    setBusy(true);
    setFailure(null);
    setFailureDetail(null);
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
    busy,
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
      setFailure(null);
    setFailureDetail(null);
      setDismissing(message);
    },
    closeDismiss: () => setDismissing(null),
    dismiss,
    restore,
    sends,
    sendsFailed,
    retrySend,
  };
}
