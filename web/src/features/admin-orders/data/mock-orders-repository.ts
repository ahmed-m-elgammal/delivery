import type { ActionResult } from '../domain/order-actions';
import { canAssign, canCancel, canConfirm } from '../domain/order-actions';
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
  listParts: (orderId) => {
    const row = findOrder(orderId);
    return later(
      row
        ? [{
            id: `${orderId}-part`,
            vendorNameAr: row.vendorNamesAr[0] ?? '',
            vendorNameEn: row.vendorNamesEn[0] ?? '',
            statusCode: row.statusCode,
            fulfilment: row.fulfilment,
            isHeld: row.needsConfirmationCall,
          }]
        : [],
    );
  },
  listRefusalReasons: () =>
    later([
      { code: 'wrong_item', nameAr: 'صنف غلط', nameEn: 'Wrong item', actors: ['admin', 'rider'] },
      { code: 'theft', nameAr: 'سرقة متثبتة', nameEn: 'Proven theft', actors: ['admin'] },
    ]),
  recordRefusal: (orderId) => {
    const row = findOrder(orderId);
    if (!row) return later({ ok: false as const, reason: 'partNotFound' as const });
    if (!canCancel(row, STEPS)) return later({ ok: false as const, reason: 'closed' as const });
    return later({ ok: true as const, row: saveOrder({ ...row, statusCode: CANCELLED_CODE }) });
  },
  confirmOrder: (orderId) => {
    const row = findOrder(orderId);
    let result: ActionResult;
    if (!row) result = { ok: false, reason: 'unavailable' };
    else if (!canConfirm(row)) result = { ok: false, reason: 'notAllowed' };
    else result = { ok: true, row: saveOrder({ ...row, needsConfirmationCall: false }) };
    return later(result);
  },
  cancelOrder: (orderId, reason) => {
    const row = findOrder(orderId);
    let result: ActionResult;
    if (!row) result = { ok: false, reason: 'unavailable' };
    else if (!canCancel(row, STEPS)) result = { ok: false, reason: 'alreadyFinal' };
    else
      result = {
        ok: true,
        row: saveOrder({ ...row, statusCode: CANCELLED_CODE, cancelReason: (reason ?? '').trim() }),
      };
    return later(result);
  },
};
