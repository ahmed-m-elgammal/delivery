'use client';

import { useCallback, useEffect, useMemo, useState } from 'react';
import { VendorPromosError, vendorPromosRepository } from '../data';
import {
  filterPromos,
  liveCount,
  switchDirection,
  type Promo,
  type PromoFilter,
} from '../domain/promos';

export interface PromosState {
  status: 'loading' | 'error' | 'ready';
  promos: Promo[];
  visible: Promo[];
  active: number;
  filter: PromoFilter;
  setFilter: (filter: PromoFilter) => void;
  /** Submits a draft for approval, or switches a live code off. */
  toggle: (id: string) => Promise<void>;
  canToggle: (promo: Promo) => boolean;
  /** A write is in flight: the switches wait rather than sending twice. */
  busy: boolean;
  /** The last write's refusal, already localized by the screen. */
  failure: string | null;
  reload: () => void;
}

/**
 * The branch's promos, read from vendor_promos_list (0141) and written back
 * through vendor_set_promo_active. A write reloads from the server instead of
 * trusting what it just sent, because approval is the server's decision: the
 * vendor asks, Marketak answers.
 */
export function usePromos(branchId: string): PromosState {
  const [promos, setPromos] = useState<Promo[]>([]);
  const [status, setStatus] = useState<PromosState['status']>('loading');
  const [filter, setFilter] = useState<PromoFilter>('all');
  const [busy, setBusy] = useState(false);
  const [failure, setFailure] = useState<string | null>(null);
  const [reloadKey, setReloadKey] = useState(0);
  const reload = useCallback(() => setReloadKey((key) => key + 1), []);

  useEffect(() => {
    if (!branchId) return undefined;
    let alive = true;
    setStatus('loading');
    vendorPromosRepository
      .list(branchId)
      .then((rows) => {
        if (!alive) return;
        setPromos(rows);
        setStatus('ready');
      })
      .catch(() => {
        if (alive) setStatus('error');
      });
    return () => {
      alive = false;
    };
  }, [branchId, reloadKey]);

  const canToggle = useCallback((promo: Promo) => switchDirection(promo) !== null, []);

  const toggle = useCallback(
    async (id: string) => {
      const promo = promos.find((one) => one.id === id);
      const active = promo ? switchDirection(promo) : null;
      if (!promo || active === null) return;
      setBusy(true);
      setFailure(null);
      try {
        await vendorPromosRepository.setActive(promo.id, active);
        setPromos(await vendorPromosRepository.list(branchId));
      } catch (error) {
        setFailure(error instanceof VendorPromosError ? error.code : 'failed');
      } finally {
        setBusy(false);
      }
    },
    [branchId, promos],
  );

  return {
    status,
    promos,
    visible: useMemo(() => filterPromos(promos, filter), [promos, filter]),
    active: useMemo(() => liveCount(promos), [promos]),
    filter,
    setFilter,
    toggle,
    canToggle,
    busy,
    failure,
    reload,
  };
}
