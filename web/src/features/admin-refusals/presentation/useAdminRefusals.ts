'use client';

import { useCallback, useEffect, useState } from 'react';
import { supabaseClient } from '@/lib/supabase';
import { createRefusalsRepository } from '../data/supabase-refusals-repository';
import type { RefusalFailure, RefusalPolicy, RefusalRow } from '../domain/refusals';

/**
 * Which panel asked for the write that failed. One shared failure string used to
 * render in three places at once, so a policy write also looked like a broken
 * record panel.
 */
export type RefusalFailureFrom = 'load' | 'change' | 'waive' | 'policy' | 'record';

export interface AdminRefusalsState {
  status: 'loading' | 'error' | 'ready';
  rows: RefusalRow[];
  /** The parts of the order the admin is about to record a refusal on. */
  parts: Array<{ id: string; vendorName: string; statusCode: string }> | null;
  policy: RefusalPolicy | null;
  failure: RefusalFailure | null;
  failureFrom: RefusalFailureFrom | null;
  busy: boolean;
  from: string;
  to: string;
  setFrom: (day: string) => void;
  setTo: (day: string) => void;
  reload: () => void;
  setPayer: (reason: string, costLine: string, itemClass: string, payer: string | null) => Promise<void>;
  changeOutcome: (
    partId: string,
    reason: string,
    payerFee: string,
    payerFood: string,
    note: string,
  ) => Promise<void>;
  waive: (customerId: string, amount: number, note: string) => Promise<void>;
  findParts: (orderCode: string) => Promise<void>;
  record: (partId: string, reasonCode: string, note: string) => Promise<void>;
}

/** The one shared client, or a failure the screen words as "try again". */
function requireClient() {
  if (!supabaseClient) throw new Error('unavailable');
  return supabaseClient;
}

/** All the logic; the view only renders this state. */
export function useAdminRefusals(): AdminRefusalsState {
  const [rows, setRows] = useState<RefusalRow[]>([]);
  const [parts, setParts] = useState<AdminRefusalsState['parts']>(null);
  const [policy, setPolicy] = useState<RefusalPolicy | null>(null);
  const [status, setStatus] = useState<'loading' | 'error' | 'ready'>('loading');
  const [failure, setFailure] = useState<RefusalFailure | null>(null);
  const [failureFrom, setFailureFrom] = useState<RefusalFailureFrom | null>(null);
  const [busy, setBusy] = useState(false);
  const [from, setFrom] = useState('');
  const [to, setTo] = useState('');

  const load = useCallback(async () => {
    setStatus('loading');
    setFailure(null);
    try {
      const repository = createRefusalsRepository(requireClient());
      const [nextRows, nextPolicy] = await Promise.all([
        repository.list(from, to),
        repository.policy(),
      ]);
      setRows(nextRows);
      setPolicy(nextPolicy);
      setStatus('ready');
    } catch (error) {
      setFailure((error as Error).message as RefusalFailure);
      setStatus('error');
    }
  }, [from, to]);

  useEffect(() => {
    void load();
  }, [load]);

  /**
   * One write, then a reload. A failure is stored AND rethrown, so the panel
   * that asked keeps itself open: a rejected correction used to close on a
   * resolved promise and report nothing, which reads as "done" while the list
   * never changed.
   */
  const act = useCallback(
    async (run: () => Promise<void>, from: RefusalFailureFrom) => {
      setBusy(true);
      setFailure(null);
      setFailureFrom(null);
      try {
        await run();
        await load();
      } catch (error) {
        setFailure((error as Error).message as RefusalFailure);
        setFailureFrom(from);
        throw error;
      } finally {
        setBusy(false);
      }
    },
    [load],
  );

  return {
    status,
    rows,
    parts,
    policy,
    failure,
    failureFrom,
    busy,
    from,
    to,
    setFrom,
    setTo,
    reload: () => void load(),
    setPayer: (reason, costLine, itemClass, payer) =>
      act(async () => {
        const repository = createRefusalsRepository(requireClient());
        setPolicy(await repository.setPayer(reason, costLine, itemClass, payer));
      }, 'policy'),
    changeOutcome: (partId, reason, payerFee, payerFood, note) =>
      act(async () => {
        const repository = createRefusalsRepository(requireClient());
        await repository.changeOutcome(partId, reason, payerFee, payerFood, note);
      }, 'change'),
    waive: (customerId, amount, note) =>
      act(async () => {
        const repository = createRefusalsRepository(requireClient());
        await repository.waive(customerId, amount, note);
      }, 'waive'),
    findParts: async (orderCode) => {
      setFailure(null);
      setFailureFrom(null);
      try {
        const repository = createRefusalsRepository(requireClient());
        setParts(await repository.partsOfOrder(orderCode));
      } catch (error) {
        setParts([]);
        setFailure((error as Error).message as RefusalFailure);
        setFailureFrom('record');
      }
    },
    record: (partId, reasonCode, note) =>
      act(async () => {
        const repository = createRefusalsRepository(requireClient());
        await repository.record(partId, reasonCode, note);
        setParts(null);
      }, 'record'),
  };
}
