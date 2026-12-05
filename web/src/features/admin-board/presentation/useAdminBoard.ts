'use client';

import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { adminOpsRepository } from '@/features/admin-ops/data';
import { adminOrdersRepository } from '../../admin-orders/data';
import type { OrderActions } from '../../admin-orders/domain/order-actions';
import type { AdminOrderRow, OrderStatusStep } from '../../admin-orders/domain/orders';
import { lateByCode, type LatePart } from '../../admin-orders/presentation/plain-orders';
import { useOrderActions } from '../../admin-orders/presentation/useOrderActions';
import { afterFailure } from '@/components/ui/stale-state';
import { adminBoardRepository } from '../data';
import { applyUpsert, layoutBoard, type BoardConnection, type BoardLayout } from '../domain/board';

/** How often the board re-reads the stuck rows, however many events arrive. */
const LATE_REFRESH_MS = 10_000;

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
  const lateReadAt = useRef(0);
  const lateTimer = useRef<ReturnType<typeof setTimeout> | null>(null);
  const readLate = useCallback(() => {
    lateReadAt.current = Date.now();
    // a failed read keeps the last good map, so a late card never clears itself
    adminOpsRepository
      .stuckOrders()
      .then((stuck) => setLate(lateByCode(stuck.rows, stuck.asOf)))
      .catch(() => undefined);
  }, []);
  // A live board upserts on every order change, and each one would otherwise buy
  // its own stuck read. The minutes are carried forward on the card's own clock,
  // so one read every LATE_REFRESH_MS is enough: events inside the window fold
  // into the next one, and the first read after a quiet spell goes immediately.
  const refreshLate = useCallback(() => {
    if (lateTimer.current !== null) return;
    const wait = Math.max(0, LATE_REFRESH_MS - (Date.now() - lateReadAt.current));
    if (wait === 0) {
      readLate();
      return;
    }
    lateTimer.current = setTimeout(() => {
      lateTimer.current = null;
      readLate();
    }, wait);
  }, [readLate]);
  useEffect(
    () => () => {
      if (lateTimer.current !== null) clearTimeout(lateTimer.current);
    },
    [],
  );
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
