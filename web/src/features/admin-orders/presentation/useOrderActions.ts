'use client';

import { useMemo } from 'react';
import { adminOrdersRepository } from '../data';
import type { OrderActions } from '../domain/order-actions';
import type { AdminOrderRow } from '../domain/orders';

/**
 * The card's three writes, wired to the data seam. Whoever shows cards passes
 * `onChanged` to take the server's answer: the list replaces the row, the live
 * board moves or removes it.
 */
export function useOrderActions(onChanged: (row: AdminOrderRow) => void): OrderActions {
  return useMemo(
    () => ({
      listRiders: () => adminOrdersRepository.listRiders(),
      assignRider: async (orderId, riderId) => {
        const result = await adminOrdersRepository.assignRider(orderId, riderId);
        if (result.ok) onChanged(result.row);
        return result;
      },
      listParts: (orderId) => adminOrdersRepository.listParts(orderId),
      listRefusalReasons: () => adminOrdersRepository.listRefusalReasons(),
      recordRefusal: async (orderId, partId, reasonCode, note) => {
        const result = await adminOrdersRepository.recordRefusal(
          orderId,
          partId,
          reasonCode,
          note,
        );
        if (result.ok && result.row) onChanged(result.row);
        return result.ok ? { ok: true } : result;
      },
      cancelOrder: async (orderId, reason) => {
        const result = await adminOrdersRepository.cancelOrder(orderId, reason);
        if (result.ok) onChanged(result.row);
        return result;
      },
      confirmOrder: async (orderId, note) => {
        const result = await adminOrdersRepository.confirmOrder(orderId, note);
        if (result.ok) onChanged(result.row);
        return result;
      },
    }),
    [onChanged],
  );
}
