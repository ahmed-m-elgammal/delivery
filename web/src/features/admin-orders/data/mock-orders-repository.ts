import type { ActionResult } from '../domain/order-actions';
import { canAssign, canCancel } from '../domain/order-actions';
import { pageOf } from '../domain/orders';
import type { AdminOrdersRepository } from '../domain/orders-repository';
import { RIDERS, STEPS, allOrders, findOrder, saveOrder } from './mock-order-store';

const DEMO_DELAY_MS = 350;
const CANCELLED_CODE = 'cancelled';

const later = <T,>(value: T): Promise<T> =>
  new Promise((resolve) => window.setTimeout(() => resolve(value), DEMO_DELAY_MS));

/**
 * Demo behaviour of the two writes: they change the shared demo data and the
 * screens react, with the same refusals the server will give (a closed order
 * cannot change, an own-rider or pickup order takes no rider from the admin,
 * an offline rider cannot be picked). Nothing leaves the browser.
 */
export const adminOrdersRepository: AdminOrdersRepository = {
  statuses: () => Promise.resolve(STEPS),
  page: (query) => Promise.resolve(pageOf(allOrders(), query)),
  listRiders: () => later(RIDERS.map((rider) => ({ ...rider }))),
  assignRider: (orderId, riderId) => {
    const row = findOrder(orderId);
    const rider = RIDERS.find((candidate) => candidate.id === riderId);
    let result: ActionResult;
    if (!row) result = { ok: false, reason: 'unavailable' };
    else if (!canAssign(row, STEPS)) result = { ok: false, reason: 'notAllowed' };
    else if (!rider?.online) result = { ok: false, reason: 'riderUnavailable' };
    else
      result = {
        ok: true,
        row: saveOrder({ ...row, rider: { name: rider.name, phone: rider.phone } }),
      };
    return later(result);
  },
  cancelOrder: (orderId) => {
    const row = findOrder(orderId);
    let result: ActionResult;
    if (!row) result = { ok: false, reason: 'unavailable' };
    else if (!canCancel(row, STEPS)) result = { ok: false, reason: 'alreadyFinal' };
    else result = { ok: true, row: saveOrder({ ...row, statusCode: CANCELLED_CODE }) };
    return later(result);
  },
};
