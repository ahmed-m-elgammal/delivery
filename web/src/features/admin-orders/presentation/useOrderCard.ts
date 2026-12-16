'use client';

import { useCallback, useState } from 'react';
import { releaseNoteProblem, type ActionFailure, type AdminRider, type NoteProblem, type OrderActions } from '../domain/order-actions';
import type { AdminOrderRow } from '../domain/orders';
import {
  noteProblem as noteProblemOf,
  reasonProblem,
  type OrderPart,
  type RefusalFailure,
  type RefusalReason,
} from '../domain/refusal';

export type CardPanel = 'none' | 'assign' | 'cancel' | 'refuse' | 'confirm';

export interface OrderCardState {
  panel: CardPanel;
  riders: AdminRider[] | null;
  pending: boolean;
  failure: ActionFailure | null;
  openAssign: () => void;
  openCancel: () => void;
  close: () => void;
  assign: (riderId: string) => void;
  confirmCancel: (reason: string) => void;
  parts: OrderPart[] | null;
  /** The reasons an admin may record, from the server's policy (0215). */
  refusalReasons: RefusalReason[] | null;
  refusalFailure: RefusalFailure | null;
  openRefuse: () => void;
  confirmRefusal: (partId: string, reasonCode: string, note: string) => void;
  openConfirm: () => void;
  releaseHold: (note: string) => void;
  /** Set when the note the admin typed cannot be sent. */
  noteProblem: NoteProblem | null;
}

/** One card's panel state and the two writes it can ask for. */
export function useOrderCard(row: AdminOrderRow, actions: OrderActions): OrderCardState {
  const [panel, setPanel] = useState<CardPanel>('none');
  const [riders, setRiders] = useState<AdminRider[] | null>(null);
  const [pending, setPending] = useState(false);
  const [failure, setFailure] = useState<ActionFailure | null>(null);

  const [parts, setParts] = useState<OrderPart[] | null>(null);
  const [refusalReasons, setRefusalReasons] = useState<RefusalReason[] | null>(null);
  const [refusalFailure, setRefusalFailure] = useState<RefusalFailure | null>(null);
  const [noteProblem, setNoteProblem] = useState<NoteProblem | null>(null);

  const close = useCallback(() => {
    setPanel('none');
    setFailure(null);
    setRefusalFailure(null);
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

  const openConfirm = useCallback(() => {
    setPanel('confirm');
    setFailure(null);
    setNoteProblem(null);
  }, []);

  const openRefuse = useCallback(() => {
    setPanel('refuse');
    setRefusalFailure(null);
    setParts(null);
    setRefusalReasons(null);
    actions
      .listParts(row.id)
      .then(setParts)
      .catch(() => setRefusalFailure('unavailable'));
    actions
      .listRefusalReasons()
      .then(setRefusalReasons)
      .catch(() => setRefusalFailure('unavailable'));
  }, [actions, row.id]);

  const confirmRefusal = useCallback(
    (partId: string, reasonCode: string, note: string) => {
      const problem = reasonProblem(reasonCode) ?? noteProblemOf(note);
      if (problem) {
        setRefusalFailure(problem);
        return;
      }
      setPending(true);
      setRefusalFailure(null);
      actions
        .recordRefusal(row.id, partId, reasonCode, note)
        .then((result) => {
          if (result.ok) setPanel('none');
          else setRefusalFailure(result.reason);
        })
        .catch(() => setRefusalFailure('unavailable'))
        .finally(() => setPending(false));
    },
    [actions, row.id],
  );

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
  const confirmCancel = useCallback(
    (reason: string) => run(() => actions.cancelOrder(row.id, reason)),
    [actions, row.id, run],
  );
  const releaseHold = useCallback(
    (note: string) => {
      const problem = releaseNoteProblem(note);
      setNoteProblem(problem);
      if (problem) return;
      run(() => actions.confirmOrder(row.id, note.trim()));
    },
    [actions, row.id, run],
  );

  return {
    panel, riders, pending, failure, openAssign, openCancel, close, assign, confirmCancel,
    parts, refusalReasons, refusalFailure, openRefuse, confirmRefusal, openConfirm, releaseHold,
    noteProblem,
  };
}
