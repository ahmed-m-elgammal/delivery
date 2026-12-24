'use client';

import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { afterFailure } from '@/components/ui/stale-state';
import { parsePoundsToPiasters } from '../../admin-money/domain/amount';
import {
  failureFromUnknown,
  isNotAllowedFailure,
  type MoneyFailure,
} from '../../admin-money/domain/money-error';

/**
 * The settlements screen's own reasons, beside the money ones it shares with the
 * riders screen. `statement` is a read that did not answer: it must not borrow
 * the line about the balance, because nothing was attempted, and it stays here
 * rather than in MoneyFailure so no other screen can be handed a reason it has
 * no sentence for.
 */
export type SettlementsFailure = MoneyFailure | 'statement';
import { useSettledLine } from './useSettledLine';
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
  type ShiftSettleResult,
} from '../domain/settlements';

export interface StatementWindow {
  from: string | null;
  to: string | null;
}

/** How long "Shift settled" stays on screen on its own. The shift has already
 *  left the row by then, so the line is the only thing that says what happened:
 *  long enough to read, short enough not to sit over the next settlement. */
export const SHIFT_SETTLED_VISIBLE_MS = 8_000;

/** '' is the account's whole history; any other value is that one Cairo day. */
export function windowFor(day: string): StatementWindow {
  return day === '' ? { from: null, to: null } : { from: day, to: day };
}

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
  error: SettlementsFailure | null;
  /** Why the first load failed: a refusal for want of a session is not a connection problem. */
  loadFailure: 'notAllowed' | 'failed' | null;
  /** A refresh failed while rows are on screen: the rows stay and say they may be old. */
  stale: boolean;
  /** The next page failed: the rows on screen are current, only the rest is missing. */
  loadOlderFailed: boolean;
  /** The amount just settled, until the next action. */
  justSettled: number | null;
  /** The shift just settled, until the next action (0237). */
  shiftSettled: ShiftSettleResult | null;
  setType: (type: AccountType) => void;
  select: (accountId: string | null) => void;
  setAmount: (amount: string) => void;
  setNote: (note: string) => void;
  setMethod: (method: PayoutMethod) => void;
  setDay: (day: string) => void;
  settle: () => Promise<void>;
  /** Settles the selected rider's open shift at the figure the server works
   *  out of that shift's own rows. */
  settleShift: () => Promise<void>;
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
  const [error, setError] = useState<SettlementsFailure | null>(null);
  const [loadFailure, setLoadFailure] = useState<SettlementsState['loadFailure']>(null);
  const [justSettled, setJustSettled] = useState<number | null>(null);
  const [shiftSettled, showShiftSettled] = useSettledLine<ShiftSettleResult>(
    SHIFT_SETTLED_VISIBLE_MS,
  );
  const [stale, setStale] = useState(false);
  const [loadOlderFailed, setLoadOlderFailed] = useState(false);
  const [reloadKey, setReloadKey] = useState(0);
  /** Whether the list holds rows, so a refresh keeps them instead of blanking. */
  const listShown = useRef(false);
  listShown.current = accounts.length > 0;
  /** The tab the rows on screen were fetched with, so a failed switch cannot leave the tabs claiming another. */
  const shownType = useRef<AccountType>(type);
  const reload = useCallback(() => setReloadKey((key) => key + 1), []);
  /** Which statement read is the current one; an older answer is dropped. */
  const readGeneration = useRef(0);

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
  const window = useMemo(() => windowFor(day), [day]);

  // The window is passed in, not read from this hook's own state: setDay changes
  // the day and reads in the same tick, and a callback that closed over `day`
  // answered with the previous day, so every change landed one step behind.
  // Each read carries a generation too: two quick picks can answer out of order,
  // and the older answer must not land under the newer day's label.
  const readFirstPage = useCallback(
    async (accountId: string, win: StatementWindow) => {
      const generation = (readGeneration.current += 1);
      try {
        const page = await settlementsRepository.statement(
          type, accountId, STATEMENT_PAGE_SIZE, null, win.from, win.to,
        );
        if (generation !== readGeneration.current) return;
        setStatement(page);
        // the server says whether another page exists; a full page is not proof
        setHasMoreRows(page.hasMore);
      } catch (caught) {
        // a read a newer pick has already replaced is not this screen's news
        if (generation !== readGeneration.current) return;
        // A statement that did not load is a read, not a payment: it must not
        // borrow the line that talks about the balance, because nothing was
        // attempted.
        setError(failureFromUnknown(caught) === 'notAdmin' ? 'notAdmin' : 'statement');
      }
    },
    [type],
  );

  const select = useCallback(
    (accountId: string | null) => {
      setSelectedId(accountId);
      setStatement(null);
      setAmountState('');
      setNote('');
      setMethodState('cash');
      setError(null);
      setJustSettled(null);
      showShiftSettled(null);
      setLoadOlderFailed(false);
      // a day belongs to the account it was picked on: moving from one rider to
      // the next should not carry a stale window onto the next ledger
      setDayState('');
      // closing or switching drops whatever read was in flight
      readGeneration.current += 1;
      if (accountId) void readFirstPage(accountId, windowFor(''));
    },
    [readFirstPage, showShiftSettled],
  );

  const setType = useCallback((next: AccountType) => {
    setTypeState(next);
    readGeneration.current += 1;
    setSelectedId(null);
    setStatement(null);
    setError(null);
    setJustSettled(null);
    showShiftSettled(null);
  }, [showShiftSettled]);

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
      await readFirstPage(selected.accountId, window);
    } catch (caught) {
      setError(failureFromUnknown(caught));
      // the balance may have moved under us: show the current one
      void settlementsRepository.accounts(type).then((rows) => setAccounts(sortAccounts(rows))).catch(() => {});
    } finally {
      setSaving(false);
    }
  }, [saving, selected, piasters, type, note, method, readFirstPage, window]);

  // 0237: settle the shift the sheet is showing. No figure is typed and none is
  // computed here: the server reads the shift's own rows and decides both the
  // amount and the direction, so this only names the shift.
  const settleShift = useCallback(async () => {
    const shift = selected?.shift;
    if (saving || !selected || !shift || shift.netPiasters === 0) return;
    setSaving(true);
    setError(null);
    try {
      const done = await settlementsRepository.settleShift(shift.id, method, note.trim());
      setNote('');
      showShiftSettled(done);
      setAccounts(sortAccounts(await settlementsRepository.accounts(type)));
      await readFirstPage(selected.accountId, window);
    } catch (caught) {
      setError(failureFromUnknown(caught));
      // the figures may have moved under us: show the current ones
      void settlementsRepository.accounts(type).then((rows) => setAccounts(sortAccounts(rows))).catch(() => {});
    } finally {
      setSaving(false);
    }
  }, [saving, selected, type, note, method, readFirstPage, window, showShiftSettled]);

  const loadOlder = useCallback(async () => {
    const last = statement?.rows[statement.rows.length - 1];
    if (!selected || !statement || !last) return;
    const generation = readGeneration.current;
    try {
      const page = await settlementsRepository.statement(
        type, selected.accountId, STATEMENT_PAGE_SIZE, last.id, window.from, window.to,
      );
      // the day or the account moved while this page was in flight: it belongs
      // to a list that is no longer on screen
      if (generation !== readGeneration.current) return;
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
      if (!selected) return;
      // the day is part of the read, so the statement is fetched again from its
      // first page rather than filtered on screen: the server holds the window.
      // The rows go first, so a read that fails cannot leave the old day's rows
      // sitting under the new day's label.
      setStatement(null);
      setHasMoreRows(false);
      setError(null);
      void readFirstPage(selected.accountId, windowFor(next));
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
    shiftSettled,
    setType,
    select,
    setAmount: (value) => {
      setAmountState(value);
      setJustSettled(null);
      showShiftSettled(null);
    },
    setNote,
    setMethod: (value) => {
      setMethodState(value);
      setJustSettled(null);
    },
    settle,
    settleShift,
    loadOlder,
    reload,
  };
}
