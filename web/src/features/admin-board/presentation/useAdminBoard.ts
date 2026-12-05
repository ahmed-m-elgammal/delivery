'use client';

import { useCallback, useEffect, useMemo, useState } from 'react';
import { adminOrdersRepository } from '../../admin-orders/data';
import type { OrderActions } from '../../admin-orders/domain/order-actions';
import type { AdminOrderRow, OrderStatusStep } from '../../admin-orders/domain/orders';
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
  const [failed, setFailed] = useState(false);
  const [reloadKey, setReloadKey] = useState(0);
  const reload = useCallback(() => setReloadKey((key) => key + 1), []);
  const applyChanged = useCallback(
    (row: AdminOrderRow) => setRows((current) => applyUpsert(current ?? [], row, steps ?? [])),
    [steps],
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
    return adminBoardRepository.subscribe({
      onConnectionChange: setConnection,
      onSnapshot: (snapshot) => setRows(snapshot),
      onUpsert: (row) => setRows((current) => applyUpsert(current ?? [], row, steps)),
    });
  }, [steps, reloadKey]);

  const layout = useMemo(() => layoutBoard(steps ?? [], rows ?? []), [steps, rows]);
  const rowsShown = rows !== null && rows.length > 0;
  const status = failed && !rowsShown ? 'error' : steps === null || rows === null ? 'loading' : 'ready';
  // a live board is stale when its feed is gone, not only when a load failed
  const stale = (failed && rowsShown) || (rowsShown && connection === 'offline');

  return { status, connection, stale, steps: steps ?? [], layout, actions, openCount: rows?.length ?? 0, reload };
}
