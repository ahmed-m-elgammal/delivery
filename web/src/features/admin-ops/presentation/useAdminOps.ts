'use client';

import { useCallback, useEffect, useRef, useState } from 'react';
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
  const [reloadKey, setReloadKey] = useState(0);
  /** One counter per load, so a slow answer for an older switch cannot land. */
  const mainGeneration = useRef(0);
  const refusalGeneration = useRef(0);

  useEffect(() => {
    const id = mainGeneration.current + 1;
    mainGeneration.current = id;
    setMainStatus('loading');
    Promise.all([adminOpsRepository.timing(period), adminOpsRepository.vendorQuality(period)])
      .then(([nextTiming, nextQuality]) => {
        if (id !== mainGeneration.current) return;
        setTiming(nextTiming);
        setQuality(nextQuality);
        setMainStatus('ready');
      })
      .catch((error: unknown) => {
        if (id !== mainGeneration.current) return;
        setFailure(error instanceof OpsError ? error.code : 'failed');
        setMainStatus('error');
      });
  }, [period, reloadKey]);

  useEffect(() => {
    const id = refusalGeneration.current + 1;
    refusalGeneration.current = id;
    setRefusalStatus('loading');
    adminOpsRepository
      .refusalCost(period, group)
      .then((next) => {
        if (id !== refusalGeneration.current) return;
        setRefusal(next);
        setRefusalStatus('ready');
      })
      .catch((error: unknown) => {
        if (id !== refusalGeneration.current) return;
        setFailure(error instanceof OpsError ? error.code : 'failed');
        setRefusalStatus('error');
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
    setPeriod,
    setGroup,
    reload,
  };
}
