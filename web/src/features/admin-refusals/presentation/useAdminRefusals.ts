'use client';

import { useCallback, useEffect, useState } from 'react';
import { supabaseClient } from '@/lib/supabase';
import { createRefusalsRepository } from '../data/supabase-refusals-repository';
import type { RefusalFailure, RefusalPolicy, RefusalRow } from '../domain/refusals';

export interface AdminRefusalsState {
  status: 'loading' | 'error' | 'ready';
  rows: RefusalRow[];
  policy: RefusalPolicy | null;
  failure: RefusalFailure | null;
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
}

/** The one shared client, or a failure the screen words as "try again". */
function requireClient() {
  if (!supabaseClient) throw new Error('unavailable');
  return supabaseClient;
}

/** All the logic; the view only renders this state. */
export function useAdminRefusals(): AdminRefusalsState {
  const [rows, setRows] = useState<RefusalRow[]>([]);
  const [policy, setPolicy] = useState<RefusalPolicy | null>(null);
  const [status, setStatus] = useState<'loading' | 'error' | 'ready'>('loading');
  const [failure, setFailure] = useState<RefusalFailure | null>(null);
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

  const act = useCallback(
    async (run: () => Promise<void>) => {
      setBusy(true);
      setFailure(null);
      try {
        await run();
        await load();
      } catch (error) {
        setFailure((error as Error).message as RefusalFailure);
      } finally {
        setBusy(false);
      }
    },
    [load],
  );

  return {
    status,
    rows,
    policy,
    failure,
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
      }),
    changeOutcome: (partId, reason, payerFee, payerFood, note) =>
      act(async () => {
        const repository = createRefusalsRepository(requireClient());
        await repository.changeOutcome(partId, reason, payerFee, payerFood, note);
      }),
    waive: (customerId, amount, note) =>
      act(async () => {
        const repository = createRefusalsRepository(requireClient());
        await repository.waive(customerId, amount, note);
      }),
  };
}
