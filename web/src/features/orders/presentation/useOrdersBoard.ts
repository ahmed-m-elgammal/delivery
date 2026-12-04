'use client';

import { useCallback, useEffect, useMemo, useState } from 'react';
import { ordersRepository } from '../data';
import type { BoardQuery } from '../domain/orders-repository';
import type { ConnectionState, OrderStatus, OrdersBoard, VendorOrder } from '../domain/types';
import { sortNewestFirst } from '../domain/types';

export interface OrdersBoardState {
  board: OrdersBoard | null;
  connection: ConnectionState;
  error: string | null;
  pending: string[];
  latestArrival: string | null;
  byStatus: Record<OrderStatus, VendorOrder[]>;
  unaccepted: VendorOrder[];
  accept: (orderNumber: string) => Promise<void>;
  reject: (orderNumber: string) => Promise<void>;
  markReady: (orderNumber: string) => Promise<void>;
  reload: () => void;
}

const EMPTY_BY_STATUS: Record<OrderStatus, VendorOrder[]> = {
  new: [],
  preparing: [],
  ready: [],
};

/**
 * All of the live-board logic: it opens the Realtime subscription, keeps the
 * board in memory, and runs the three vendor actions. The view renders state
 * and forwards events only (AGENTS.md rule 1, applied to the dashboards).
 */
export function useOrdersBoard(query: BoardQuery): OrdersBoardState {
  const { vendorId, branchId, paused = false } = query;
  const [board, setBoard] = useState<OrdersBoard | null>(null);
  const [connection, setConnection] = useState<ConnectionState>('connecting');
  const [error, setError] = useState<string | null>(null);
  const [pending, setPending] = useState<string[]>([]);
  const [latestArrival, setLatestArrival] = useState<string | null>(null);
  const [reloadKey, setReloadKey] = useState(0);

  useEffect(() => {
    if (!branchId) return;
    setError(null);
    const unsubscribe = ordersRepository.subscribe(
      { vendorId, branchId, paused },
      {
        onConnectionChange: setConnection,
        onSnapshot: (snapshot) => setBoard(snapshot),
        onOrderUpserted: (order) => {
          setBoard((current) =>
            current
              ? {
                  ...current,
                  orders: sortNewestFirst([
                    order,
                    ...current.orders.filter((item) => item.number !== order.number),
                  ]),
                }
              : current,
          );
          if (order.status === 'new') setLatestArrival(order.number);
        },
        onOrderRemoved: (orderNumber) =>
          setBoard((current) =>
            current
              ? { ...current, orders: current.orders.filter((item) => item.number !== orderNumber) }
              : current,
          ),
      },
    );
    return unsubscribe;
  }, [vendorId, branchId, paused, reloadKey]);

  const runAction = useCallback(
    async (orderNumber: string, action: () => Promise<unknown>) => {
      setPending((current) => [...current, orderNumber]);
      setError(null);
      try {
        await action();
      } catch {
        setError('action-failed');
      } finally {
        setPending((current) => current.filter((number) => number !== orderNumber));
      }
    },
    [],
  );

  const accept = useCallback(
    (orderNumber: string) =>
      runAction(orderNumber, async () => {
        const updated = await ordersRepository.accept(orderNumber);
        setBoard((current) =>
          current
            ? {
                ...current,
                todaySalesPiasters: current.todaySalesPiasters + updated.totalPiasters,
                orders: current.orders.map((order) =>
                  order.number === orderNumber ? updated : order,
                ),
              }
            : current,
        );
      }),
    [runAction],
  );

  const reject = useCallback(
    (orderNumber: string) =>
      runAction(orderNumber, async () => {
        await ordersRepository.reject(orderNumber);
        setBoard((current) =>
          current
            ? { ...current, orders: current.orders.filter((order) => order.number !== orderNumber) }
            : current,
        );
      }),
    [runAction],
  );

  const markReady = useCallback(
    (orderNumber: string) =>
      runAction(orderNumber, async () => {
        const updated = await ordersRepository.markReady(orderNumber);
        setBoard((current) =>
          current
            ? {
                ...current,
                orders: current.orders.map((order) =>
                  order.number === orderNumber ? updated : order,
                ),
              }
            : current,
        );
      }),
    [runAction],
  );

  const byStatus = useMemo(() => {
    if (!board) return EMPTY_BY_STATUS;
    const grouped: Record<OrderStatus, VendorOrder[]> = {
      new: [],
      preparing: [],
      ready: [],
    };
    for (const order of sortNewestFirst(board.orders)) grouped[order.status].push(order);
    return grouped;
  }, [board]);

  const unaccepted = useMemo(() => byStatus.new, [byStatus]);

  return {
    board,
    connection,
    error,
    pending,
    latestArrival,
    byStatus,
    unaccepted,
    accept,
    reject,
    markReady,
    reload: () => setReloadKey((key) => key + 1),
  };
}
