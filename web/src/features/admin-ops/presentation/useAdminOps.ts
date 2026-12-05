'use client';

import { useCallback, useEffect, useRef, useState } from 'react';
import { afterFailure } from '@/components/ui/stale-state';
import { adminOpsRepository } from '../data';
import {
  DEFAULT_PERIOD,
  OpsError,
  type KpiPeriod,
  type OpsFailure,
  type OpsTiming,
  type RefusalCost,
  type RefusalGroup,
  type VendorQuality,
} from '../domain/ops';

type Status = 'loading' | 'error' | 'ready';

export interface AdminOpsState {
  /** Timings and vendor quality follow the period switch. */
  mainStatus: Status;
  timing: OpsTiming | null;
  quality: VendorQuality | null;
  /** Refusals follow the period and their own customer/rider switch. */
  refusalStatus: Status;
  refusal: RefusalCost | null;
  period: KpiPeriod;
  group: RefusalGroup;
  failure: OpsFailure | null;
  /** A refresh failed while rows are on screen: the rows stay and say they may be old. */
  stale: boolean;
  setPeriod: (period: KpiPeriod) => void;
  setGroup: (group: RefusalGroup) => void;
  reload: () => void;
}

/** All operations logic; the cards only render this state. */
export function useAdminOps(): AdminOpsState {
  const [timing, setTiming] = useState<OpsTiming | null>(null);
  const [quality, setQuality] = useState<VendorQuality | null>(null);
  const [refusal, setRefusal] = useState<RefusalCost | null>(null);
  const [mainStatus, setMainStatus] = useState<Status>('loading');
  const [refusalStatus, setRefusalStatus] = useState<Status>('loading');
  const [period, setPeriod] = useState<KpiPeriod>(DEFAULT_PERIOD);
  const [group, setGroup] = useState<RefusalGroup>('customer');
  const [failure, setFailure] = useState<OpsFailure | null>(null);
  const [mainStale, setMainStale] = useState(false);
  const [refusalStale, setRefusalStale] = useState(false);
  /** Whether this block has ever loaded, so a refresh keeps the rows instead of blanking. */
  const loadedMain = useRef(false);
  /** The window the cards on screen were fetched with, so a failed switch cannot leave the switch claiming another. */
  const shownPeriod = useRef<KpiPeriod>(period);
  const loadedRefusal = useRef(false);
  const [reloadKey, setReloadKey] = useState(0);
  /** One counter per load, so a slow answer for an older switch cannot land. */
  const mainGeneration = useRef(0);
  const refusalGeneration = useRef(0);

  useEffect(() => {
    const id = mainGeneration.current + 1;
    mainGeneration.current = id;
    if (!loadedMain.current) setMainStatus('loading');
    Promise.all([adminOpsRepository.timing(period), adminOpsRepository.vendorQuality(period)])
      .then(([nextTiming, nextQuality]) => {
        if (id !== mainGeneration.current) return;
        setTiming(nextTiming);
        setQuality(nextQuality);
        shownPeriod.current = period;
        loadedMain.current = true;
        setMainStatus('ready');
        setMainStale(false);
      })
      .catch((error: unknown) => {
        if (id !== mainGeneration.current) return;
        const code = error instanceof OpsError ? error.code : 'failed';
        setFailure(code);
        // a rejected request is not a refresh that failed: only a plain failure
        // keeps the rows up and calls them old
        const next = afterFailure(loadedMain.current, code === 'notAllowed' ? 'notAllowed' : 'failed');
        setMainStatus(code === 'failed' ? (next.status as Status) : 'error');
        setMainStale(next.stale);
        // A control must never claim a window whose result never arrived: the
        // cards on screen are the last good read, so the switch goes back to
        // the window they came from instead of staying on the one that failed.
        if (code === 'failed') setPeriod(shownPeriod.current);
      });
  }, [period, reloadKey]);

  useEffect(() => {
    const id = refusalGeneration.current + 1;
    refusalGeneration.current = id;
    if (!loadedRefusal.current) setRefusalStatus('loading');
    adminOpsRepository
      .refusalCost(period, group)
      .then((next) => {
        if (id !== refusalGeneration.current) return;
        setRefusal(next);
        loadedRefusal.current = true;
        setRefusalStatus('ready');
        setRefusalStale(false);
      })
      .catch((error: unknown) => {
        if (id !== refusalGeneration.current) return;
        const code = error instanceof OpsError ? error.code : 'failed';
        setFailure(code);
        const next = afterFailure(loadedRefusal.current, code === 'notAllowed' ? 'notAllowed' : 'failed');
        setRefusalStatus(code === 'failed' ? (next.status as Status) : 'error');
        setRefusalStale(next.stale);
      });
  }, [period, group, reloadKey]);

  const reload = useCallback(() => {
    setFailure(null);
    setReloadKey((key) => key + 1);
  }, []);

  return {
    mainStatus,
    timing,
    quality,
    refusalStatus,
    refusal,
    period,
    group,
    failure,
    stale: mainStale || refusalStale,
    setPeriod,
    setGroup,
    reload,
  };
}
