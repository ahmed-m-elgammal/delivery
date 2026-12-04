import {
  pageOf,
  type AdminOrderRow,
  type OrderStatusStep,
} from '../domain/orders';
import type { AdminOrdersRepository } from '../domain/orders-repository';

const STEPS: OrderStatusStep[] = [
  { code: 'placed', labelKey: 'admin.orders.step.placed', tone: 'warning' },
  { code: 'preparing', labelKey: 'admin.orders.step.preparing', tone: 'primary' },
  { code: 'on_the_way', labelKey: 'admin.orders.step.onTheWay', tone: 'primary' },
  { code: 'delivered', labelKey: 'admin.orders.step.delivered', tone: 'success' },
  { code: 'cancelled', labelKey: 'admin.orders.step.cancelled', tone: 'error' },
];

const row = (
  n: number,
  placedAt: string,
  statusCode: string,
  vendors: [string, string][],
  totalPiasters: number,
  extra: Partial<AdminOrderRow> = {},
): AdminOrderRow => ({
  id: `o${n}`,
  code: `MK-${1040 + n}`,
  placedAt,
  statusCode,
  vendorNamesAr: vendors.map(([ar]) => ar),
  vendorNamesEn: vendors.map(([, en]) => en),
  fulfilment: 'delivery',
  totalPiasters,
  needsConfirmationCall: false,
  ...extra,
});

const ABU: [string, string] = ['أبو طارق', 'Abu Tarek'];
const PIZZA: [string, string] = ['بيتزا كورنر', 'Pizza Corner'];
const SALAM: [string, string] = ['ماركت السلام', 'El Salam Market'];

const ROWS: AdminOrderRow[] = [
  row(9, '2026-12-04T01:48:00', 'placed', [ABU], 27000),
  row(8, '2026-12-04T01:20:00', 'preparing', [PIZZA], 15250, { needsConfirmationCall: true }),
  row(7, '2026-12-03T21:05:00', 'on_the_way', [ABU, SALAM], 38000),
  row(6, '2026-12-03T20:40:00', 'delivered', [SALAM], 21000, { fulfilment: 'pickup' }),
  row(5, '2026-12-03T19:12:00', 'delivered', [ABU], 26500),
  row(4, '2026-12-03T18:30:00', 'cancelled', [PIZZA], 12000),
  row(3, '2026-12-02T22:10:00', 'delivered', [ABU], 33750),
  row(2, '2026-12-02T20:00:00', 'delivered', [PIZZA, ABU], 41000),
  row(1, '2026-12-02T13:25:00', 'delivered', [SALAM], 17500),
];

export const adminOrdersRepository: AdminOrdersRepository = {
  statuses: () => Promise.resolve(STEPS),
  page: (query) => Promise.resolve(pageOf([...ROWS], query)),
};
