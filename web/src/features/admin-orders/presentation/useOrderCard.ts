'use client';

import { useCallback, useState } from 'react';
import type { ActionFailure, AdminRider, OrderActions } from '../domain/order-actions';
import type { AdminOrderRow } from '../domain/orders';

export type CardPanel = 'none' | 'assign' | 'cancel';

export interface OrderCardState {
  panel: CardPanel;
  riders: AdminRider[] | null;
  pending: boolean;
  failure: ActionFailure | null;
  openAssign: () => void;
  openCancel: () => void;
  close: () => void;
  assign: (riderId: string) => void;
  confirmCancel: () => void;
}

/** One card's panel state and the two writes it can ask for. */
export function useOrderCard(row: AdminOrderRow, actions: OrderActions): OrderCardState {
  const [panel, setPanel] = useState<CardPanel>('none');
  const [riders, setRiders] = useState<AdminRider[] | null>(null);
  const [pending, setPending] = useState(false);
  const [failure, setFailure] = useState<ActionFailure | null>(null);

  const close = useCallback(() => {
    setPanel('none');
    setFailure(null);
  }, []);

  const openAssign = useCallback(() => {
    setPanel('assign');
    setFailure(null);
    setRiders(null);
    actions
      .listRiders()
      .then(setRiders)
      .catch(() => setFailure('unavailable'));
  }, [actions]);

  const openCancel = useCallback(() => {
    setPanel('cancel');
    setFailure(null);
  }, []);

  const run = useCallback(
    (write: () => ReturnType<OrderActions['cancelOrder']>) => {
      setPending(true);
      setFailure(null);
      write()
        .then((result) => {
          if (result.ok) setPanel('none');
          else setFailure(result.reason);
        })
        .catch(() => setFailure('unavailable'))
        .finally(() => setPending(false));
    },
    [],
  );

  const assign = useCallback(
    (riderId: string) => run(() => actions.assignRider(row.id, riderId)),
    [actions, row.id, run],
  );
  const confirmCancel = useCallback(() => run(() => actions.cancelOrder(row.id)), [actions, row.id, run]);

  return { panel, riders, pending, failure, openAssign, openCancel, close, assign, confirmCancel };
}
