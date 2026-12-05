'use client';

import { useCallback, useEffect, useMemo, useState } from 'react';
import { ordersRepository } from '../data';
import type { BoardQuery } from '../domain/orders-repository';
import type { ConnectionState, OrdersBoard, VendorOrder, VendorStep } from '../domain/types';
import { sortNewestFirst } from '../domain/types';

export interface OrdersBoardState {
  board: OrdersBoard | null;
  connection: ConnectionState;
  error: string | null;
  /** The live feed dropped while cards are on screen: they stay and say they may be old. */
  stale: boolean;
  /** A one-line message that is not an error, e.g. the card is gone. */
  notice: string | null;
  /** Part ids with an action in flight. */
  pending: string[];
  latestArrival: string | null;
  byStatus: Record<string, VendorOrder[]>;
  unaccepted: VendorOrder[];
  accept: (partId: string) => Promise<void>;
  reject: (partId: string) => Promise<void>;
  markReady: (partId: string) => Promise<void>;
  /** collected, picked_up, on_the_way, delivered */
  advance: (partId: string, step: VendorStep) => Promise<void>;
  reload: () => void;
}

const EMPTY_BY_STATUS: Record<string, VendorOrder[]> = {
  new: [],
  preparing: [],
  ready: [],
  out: [],
};

/** The server code on a failed action ('not_your_order', ...), if there is one. */
function failureCode(error: unknown): string {
  const code = (error as { code?: unknown } | null)?.code;
  return typeof code === 'string' ? code : 'unknown';
}

const upsert = (orders: VendorOrder[], order: VendorOrder): VendorOrder[] =>
  sortNewestFirst([order, ...orders.filter((item) => item.partId !== order.partId)]);

/** A step that ends the order takes the card off the board. */
const TERMINAL_STEPS: VendorStep[] = ['collected', 'delivered'];

/**
 * All of the live-board logic: it opens the Realtime subscription, keeps the
 * board in memory, and runs the vendor's actions. The view renders state
 * and forwards events only (AGENTS.md rule 1, applied to the dashboards).
 *
 * Cards are keyed by part id, never by the order code: one order can have a
 * part per vendor and both carry the same code.
 */
export function useOrdersBoard(query: BoardQuery): OrdersBoardState {
  const { vendorId, branchId, paused = false } = query;
  const [board, setBoard] = useState<OrdersBoard | null>(null);
  const [connection, setConnection] = useState<ConnectionState>('connecting');
  const [error, setError] = useState<string | null>(null);
  const [notice, setNotice] = useState<string | null>(null);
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
            current ? { ...current, orders: upsert(current.orders, order) } : current,
          );
          if (order.status === 'new') setLatestArrival(order.partId);
        },
        onOrderRemoved: (partId) =>
          setBoard((current) =>
            current
              ? { ...current, orders: current.orders.filter((item) => item.partId !== partId) }
              : current,
          ),
      },
    );
    return unsubscribe;
  }, [vendorId, branchId, paused, reloadKey]);

  // The sales tile and the cards both come from the server, so the board is
  // re-read after an action instead of guessing the new tile locally.
  const resync = useCallback(async () => {
    try {
      const snapshot = await ordersRepository.loadBoard({ vendorId, branchId, paused });
      setBoard(snapshot);
    } catch {
      // the live feed carries the change anyway; a failed resync is not an error
    }
  }, [vendorId, branchId, paused]);

  const runAction = useCallback(
    async (partId: string, action: () => Promise<unknown>) => {
      setPending((current) => [...current, partId]);
      setError(null);
      setNotice(null);
      try {
        await action();
      } catch (failure) {
        const code = failureCode(failure);
        if (code === 'not_your_order' || code === 'part_not_found') {
          // the card was on the screen and the server no longer has it: the
          // order was rejected elsewhere, cancelled, held or picked up
          setNotice('order.gone');
          setBoard((current) =>
            current
              ? { ...current, orders: current.orders.filter((item) => item.partId !== partId) }
              : current,
          );
        } else {
          setError('action-failed');
        }
      } finally {
        setPending((current) => current.filter((id) => id !== partId));
        await resync();
      }
    },
    [resync],
  );

  const drop = useCallback((partId: string) => {
    setBoard((current) =>
      current
        ? { ...current, orders: current.orders.filter((order) => order.partId !== partId) }
        : current,
    );
  }, []);

  const accept = useCallback(
    (partId: string) =>
      runAction(partId, async () => {
        const updated = await ordersRepository.accept(partId);
        setBoard((current) =>
          current ? { ...current, orders: upsert(current.orders, updated) } : current,
        );
      }),
    [runAction],
  );

  const reject = useCallback(
    (partId: string) =>
      runAction(partId, async () => {
        await ordersRepository.reject(partId);
        drop(partId);
      }),
    [runAction, drop],
  );

  const markReady = useCallback(
    (partId: string) =>
      runAction(partId, async () => {
        const updated = await ordersRepository.markReady(partId);
        setBoard((current) =>
          current ? { ...current, orders: upsert(current.orders, updated) } : current,
        );
      }),
    [runAction],
  );

  const advance = useCallback(
    (partId: string, step: VendorStep) =>
      runAction(partId, async () => {
        const updated = await ordersRepository.advance(partId, step);
        if (TERMINAL_STEPS.includes(step)) drop(partId);
        else setBoard((current) => (current ? { ...current, orders: upsert(current.orders, updated) } : current));
      }),
    [runAction, drop],
  );

  const byStatus = useMemo(() => {
    if (!board) return EMPTY_BY_STATUS;
    const grouped: Record<string, VendorOrder[]> = { new: [], preparing: [], ready: [], out: [] };
    for (const order of sortNewestFirst(board.orders)) {
      (grouped[order.status] ?? grouped.preparing).push(order);
    }
    return grouped;
  }, [board]);

  const unaccepted = useMemo(() => byStatus.new, [byStatus]);

  return {
    board,
    connection,
    error,
    notice,
    pending,
    latestArrival,
    byStatus,
    unaccepted,
    accept,
    reject,
    markReady,
    advance,
    stale: connection === 'reconnecting' && (board?.orders.length ?? 0) > 0,
    reload: () => setReloadKey((key) => key + 1),
  };
}
