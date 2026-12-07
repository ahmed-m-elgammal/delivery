'use client';

import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { afterFailure } from '@/components/ui/stale-state';
import { parsePoundsToPiasters } from '../../admin-money/domain/amount';
import {
  failureFromUnknown,
  isNotAllowedFailure,
  type MoneyFailure,
} from '../../admin-money/domain/money-error';
import { settlementsRepository } from '../data';
import {
  STATEMENT_PAGE_SIZE,
  amountProblem,
  settleDirectionFor,
  sortAccounts,
  totalOutstanding,
  type AccountStatement,
  type AccountType,
  type PayoutMethod,
  type SettlementAccount,
} from '../domain/settlements';

export interface SettlementsState {
  status: 'loading' | 'error' | 'ready';
  type: AccountType;
  accounts: SettlementAccount[];
  outstanding: number;
  selected: SettlementAccount | null;
  statement: AccountStatement | null;
  hasMoreRows: boolean;
  /** One Cairo day (YYYY-MM-DD) the statement is read for, or '' for all of it. */
  day: string;
  amount: string;
  note: string;
  /** How a payout went out. Ignored in the money-in direction, which is cash. */
  method: PayoutMethod;
  amountError: 'invalid' | 'exceeds' | null;
  saving: boolean;
  error: MoneyFailure | null;
  /** Why the first load failed: a refusal for want of a session is not a connection problem. */
  loadFailure: 'notAllowed' | 'failed' | null;
  /** A refresh failed while rows are on screen: the rows stay and say they may be old. */
  stale: boolean;
  /** The next page failed: the rows on screen are current, only the rest is missing. */
  loadOlderFailed: boolean;
  /** The amount just settled, until the next action. */
  justSettled: number | null;
  setType: (type: AccountType) => void;
  select: (accountId: string | null) => void;
  setAmount: (amount: string) => void;
  setNote: (note: string) => void;
  setMethod: (method: PayoutMethod) => void;
  setDay: (day: string) => void;
  settle: () => Promise<void>;
  loadOlder: () => Promise<void>;
  reload: () => void;
}

/** Settlement logic for one account type at a time. Money is only ever sent as integer piasters. */
export function useSettlements(): SettlementsState {
  const [type, setTypeState] = useState<AccountType>('rider');
  const [accounts, setAccounts] = useState<SettlementAccount[]>([]);
  const [status, setStatus] = useState<SettlementsState['status']>('loading');
  const [selectedId, setSelectedId] = useState<string | null>(null);
  const [statement, setStatement] = useState<AccountStatement | null>(null);
  const [hasMoreRows, setHasMoreRows] = useState(false);
  const [day, setDayState] = useState('');
  const [amount, setAmountState] = useState('');
  const [note, setNote] = useState('');
  const [method, setMethodState] = useState<PayoutMethod>('cash');
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState<MoneyFailure | null>(null);
  const [loadFailure, setLoadFailure] = useState<SettlementsState['loadFailure']>(null);
  const [justSettled, setJustSettled] = useState<number | null>(null);
  const [stale, setStale] = useState(false);
  const [loadOlderFailed, setLoadOlderFailed] = useState(false);
  const [reloadKey, setReloadKey] = useState(0);
  /** Whether the list holds rows, so a refresh keeps them instead of blanking. */
  const listShown = useRef(false);
  listShown.current = accounts.length > 0;
  /** The tab the rows on screen were fetched with, so a failed switch cannot leave the tabs claiming another. */
  const shownType = useRef<AccountType>(type);
  const reload = useCallback(() => setReloadKey((key) => key + 1), []);

  useEffect(() => {
    let cancelled = false;
    if (!listShown.current) setStatus('loading');
    settlementsRepository
      .accounts(type)
      .then((rows) => {
        if (cancelled) return;
        setAccounts(sortAccounts(rows));
        shownType.current = type;
        setStatus('ready');
        setLoadFailure(null);
        setStale(false);
        setLoadOlderFailed(false);
      })
      .catch((caught: unknown) => {
        if (cancelled) return;
        const failure = failureFromUnknown(caught);
        const reason = isNotAllowedFailure(failure) ? 'notAllowed' : 'failed';
        const next = afterFailure(listShown.current, reason);
        setLoadFailure(reason);
        setStatus(next.status);
        setStale(next.stale);
        // A control must never claim a filter whose result never arrived: the
        // rows on screen are the last good read, so the tab goes back to the
        // filter they came from instead of staying on the one that failed.
        if (next.stale) setTypeState(shownType.current);
      });
    return () => {
      cancelled = true;
    };
  }, [type, reloadKey]);

  const selected = useMemo(
    () => accounts.find((account) => account.accountId === selectedId) ?? null,
    [accounts, selectedId],
  );

  // a single Cairo day is the whole window; '' means the account's whole history
  const window = useMemo(
    () => (day === '' ? { from: null, to: null } : { from: day, to: day }),
    [day],
  );

  const readFirstPage = useCallback(async (accountId: string) => {
    const page = await settlementsRepository.statement(
      type, accountId, STATEMENT_PAGE_SIZE, null, window.from, window.to,
    );
    setStatement(page);
    // the server says whether another page exists; a full page is not proof
    setHasMoreRows(page.hasMore);
  }, [type, window]);

  const select = useCallback(
    (accountId: string | null) => {
      setSelectedId(accountId);
      setStatement(null);
      setAmountState('');
      setNote('');
      setMethodState('cash');
      setError(null);
      setJustSettled(null);
      setLoadOlderFailed(false);
      if (accountId) readFirstPage(accountId).catch((caught) => setError(failureFromUnknown(caught)));
    },
    [readFirstPage],
  );

  const setType = useCallback((next: AccountType) => {
    setTypeState(next);
    setSelectedId(null);
    setStatement(null);
    setError(null);
    setJustSettled(null);
  }, []);

  const piasters = parsePoundsToPiasters(amount);
  const amountError = amount.trim() === '' || !selected ? null : amountProblem(piasters, selected.balancePiasters);

  const settle = useCallback(async () => {
    if (saving || !selected || piasters === null || amountProblem(piasters, selected.balancePiasters)) return;
    const direction = settleDirectionFor(type, selected.balancePiasters);
    if (direction === null) return;
    setSaving(true);
    setError(null);
    try {
      // one balance, two directions: a positive balance is cash coming in, a
      // negative one is money going out to a rider the company owes
      if (direction === 'out') {
        await settlementsRepository.payout(selected.accountId, piasters, method, note.trim());
      } else {
        await settlementsRepository.settle(type, selected.accountId, piasters, note.trim());
      }
      setAmountState('');
      setNote('');
      setJustSettled(piasters);
      setAccounts(sortAccounts(await settlementsRepository.accounts(type)));
      await readFirstPage(selected.accountId);
    } catch (caught) {
      setError(failureFromUnknown(caught));
      // the balance may have moved under us: show the current one
      void settlementsRepository.accounts(type).then((rows) => setAccounts(sortAccounts(rows))).catch(() => {});
    } finally {
      setSaving(false);
    }
  }, [saving, selected, piasters, type, note, method, readFirstPage]);

  const loadOlder = useCallback(async () => {
    const last = statement?.rows[statement.rows.length - 1];
    if (!selected || !statement || !last) return;
    try {
      const page = await settlementsRepository.statement(
        type, selected.accountId, STATEMENT_PAGE_SIZE, last.id, window.from, window.to,
      );
      setStatement({ ...statement, rows: [...statement.rows, ...page.rows] });
      setHasMoreRows(page.hasMore);
      setLoadOlderFailed(false);
    } catch {
      // the rows already on screen are current; only the next page is missing,
      // so this gets a retry at the foot of the list and not a stale banner
      setLoadOlderFailed(true);
    }
  }, [selected, statement, type, window]);

  const setDay = useCallback(
    (next: string) => {
      setDayState(next);
      // the day is part of the read, so the statement is fetched again from its
      // first page rather than filtered on screen: the server holds the window
      if (selected) void readFirstPage(selected.accountId);
    },
    [selected, readFirstPage],
  );

  return {
    status,
    type,
    day,
    setDay,
    accounts,
    outstanding: totalOutstanding(accounts),
    selected,
    statement,
    hasMoreRows,
    amount,
    note,
    method,
    amountError,
    saving,
    error,
    loadFailure,
    stale,
    loadOlderFailed,
    justSettled,
    setType,
    select,
    setAmount: (value) => {
      setAmountState(value);
      setJustSettled(null);
    },
    setNote,
    setMethod: (value) => {
      setMethodState(value);
      setJustSettled(null);
    },
    settle,
    loadOlder,
    reload,
  };
}
