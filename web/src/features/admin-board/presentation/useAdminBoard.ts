'use client';

import { useCallback, useEffect, useMemo, useState } from 'react';
import { adminOpsRepository } from '@/features/admin-ops/data';
import { adminOrdersRepository } from '../../admin-orders/data';
import type { OrderActions } from '../../admin-orders/domain/order-actions';
import type { AdminOrderRow, OrderStatusStep } from '../../admin-orders/domain/orders';
import { lateByCode, type LatePart } from '../../admin-orders/presentation/plain-orders';
import { useOrderActions } from '../../admin-orders/presentation/useOrderActions';
import { afterFailure } from '@/components/ui/stale-state';
import { adminBoardRepository } from '../data';
import { applyUpsert, layoutBoard, type BoardConnection, type BoardLayout } from '../domain/board';

export interface AdminBoardState {
  status: 'loading' | 'error' | 'ready';
  connection: BoardConnection;
  steps: OrderStatusStep[];
  layout: BoardLayout;
  actions: OrderActions;
  openCount: number;
  /**
   * The worst part past its limit per order code, from the stuck screen's own
   * rows, or null before the first successful read: the board says nothing
   * about lateness until it knows, rather than claiming everyone is late.
   */
  late: Map<string, LatePart> | null;
  /** The board lost its feed, or failed to load, with cards on screen. */
  stale: boolean;
  reload: () => void;
}

/**
 * Live board logic: the status steps load once, then one subscription gives a
 * snapshot and later changes. The screen opens no polling loop.
 */
export function useAdminBoard(): AdminBoardState {
  const [steps, setSteps] = useState<OrderStatusStep[] | null>(null);
  const [rows, setRows] = useState<AdminOrderRow[] | null>(null);
  const [connection, setConnection] = useState<BoardConnection>('connecting');
  const [late, setLate] = useState<Map<string, LatePart> | null>(null);
  const [failed, setFailed] = useState(false);
  const [reloadKey, setReloadKey] = useState(0);
  const reload = useCallback(() => setReloadKey((key) => key + 1), []);
  // The same rule the stuck screen reads, so a card may not paint a stage tone
  // over an order that screen is showing as past its limit. A failure keeps the
  // minutes already on screen rather than clearing a late card.
  const refreshLate = useCallback(() => {
    // a failed read keeps the last good map, so a late card never clears itself
    adminOpsRepository
      .stuckOrders()
      .then((stuck) => setLate(lateByCode(stuck.rows, stuck.asOf)))
      .catch(() => undefined);
  }, []);
  const applyChanged = useCallback(
    (row: AdminOrderRow) => {
      setRows((current) => applyUpsert(current ?? [], row, steps ?? []));
      refreshLate();
    },
    [steps, refreshLate],
  );
  const actions = useOrderActions(applyChanged);

  useEffect(() => {
    let cancelled = false;
    setFailed(false);
    setSteps(null);
    setRows(null);
    adminOrdersRepository
      .statuses()
      .then((loaded) => {
        if (!cancelled) setSteps(loaded);
      })
      .catch(() => {
        if (!cancelled) setFailed(true);
      });
    return () => {
      cancelled = true;
    };
  }, [reloadKey]);

  useEffect(() => {
    if (steps === null) return;
    refreshLate();
    return adminBoardRepository.subscribe({
      onConnectionChange: setConnection,
      onSnapshot: (snapshot) => {
        setRows(snapshot);
        refreshLate();
      },
      onUpsert: (row) => {
        setRows((current) => applyUpsert(current ?? [], row, steps));
        refreshLate();
      },
    });
  }, [steps, reloadKey, refreshLate]);

  const layout = useMemo(() => layoutBoard(steps ?? [], rows ?? []), [steps, rows]);
  const rowsShown = rows !== null && rows.length > 0;
  const status = failed && !rowsShown ? 'error' : steps === null || rows === null ? 'loading' : 'ready';
  // a live board is stale when its feed is gone, not only when a load failed
  const stale = (failed && rowsShown) || (rowsShown && connection === 'offline');

  return {
    status,
    connection,
    stale,
    steps: steps ?? [],
    layout,
    actions,
    openCount: rows?.length ?? 0,
    late,
    reload,
  };
}
