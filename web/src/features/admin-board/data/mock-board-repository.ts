import { STEPS, allOrders, onOrderSaved } from '../../admin-orders/data/mock-order-store';
import { applyUpsert } from '../domain/board';
import type { AdminBoardRepository } from '../domain/board-repository';

const SNAPSHOT_DELAY_MS = 400;

/**
 * Demo stream over the same demo orders the list shows: a snapshot of the open
 * ones, then every change made anywhere (an assign or a cancel on a card) as a
 * live change, the way a Realtime channel will deliver it.
 */
export const adminBoardRepository: AdminBoardRepository = {
  subscribe(handlers) {
    handlers.onConnectionChange('connecting');
    const opened = window.setTimeout(() => {
      handlers.onSnapshot(
        allOrders().filter((row) => applyUpsert([], row, STEPS).length > 0),
      );
      handlers.onConnectionChange('live');
    }, SNAPSHOT_DELAY_MS);
    const stopChanges = onOrderSaved(handlers.onUpsert);
    return () => {
      window.clearTimeout(opened);
      stopChanges();
    };
  },
};
