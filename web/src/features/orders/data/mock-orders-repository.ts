// Fixture-backed implementation of OrdersRepository. It behaves like the
// Realtime source: one snapshot on connect, then pushes individual orders.
// Nothing here polls; swapping in the Supabase repository is a one-line change
// in the composition root (see docs/dashboard-realtime.md).
import type {
  BoardQuery,
  OrdersListQuery,
  OrdersListPage,
  OrdersRepository,
  OrdersRealtimeHandlers,
} from '../domain/orders-repository';
import type { OrdersBoard, VendorOrder } from '../domain/types';
import { sortNewestFirst } from '../domain/types';
import { createIncomingOrder, createMockBoard } from './fixtures';
import { demoPacing, vendorSettings } from '@/features/settings/domain/vendor-settings';

const CONNECT_DELAY_MS = 180;

export class MockOrdersRepository implements OrdersRepository {
  private board: OrdersBoard;
  private now: () => number;

  constructor(now: () => number = () => Date.now()) {
    this.now = now;
    this.board = createMockBoard(now());
  }

  async loadBoard(_query: BoardQuery): Promise<OrdersBoard> {
    return this.snapshot();
  }

  subscribe(query: BoardQuery, handlers: OrdersRealtimeHandlers): () => void {
    handlers.onConnectionChange('connecting');
    const timers: number[] = [];

    timers.push(
      window.setTimeout(() => {
        handlers.onConnectionChange('live');
        handlers.onSnapshot(this.snapshot());
      }, CONNECT_DELAY_MS),
    );

    // A paused branch gets no new orders; the existing ones stay put.
    if (!query.paused) {
      timers.push(
        window.setTimeout(() => {
          const incoming = createIncomingOrder(this.now());
          this.board = {
            ...this.board,
            orders: [incoming, ...this.board.orders],
          };
          handlers.onOrderUpserted(incoming);
        }, demoPacing.newOrderAfterMs),
      );
    }

    return () => {
      timers.forEach((id) => window.clearTimeout(id));
    };
  }

  async accept(orderNumber: string): Promise<VendorOrder> {
    return this.patch(orderNumber, (order) => ({
      ...order,
      status: 'preparing',
      acceptDeadlineAt: null,
      acceptedAt: new Date(this.now()).toISOString(),
      prepMinutes: vendorSettings.defaultPrepMinutes,
    }));
  }

  async reject(orderNumber: string): Promise<void> {
    this.board = {
      ...this.board,
      orders: this.board.orders.filter((order) => order.number !== orderNumber),
    };
  }

  async markReady(orderNumber: string): Promise<VendorOrder> {
    return this.patch(orderNumber, (order) => ({
      ...order,
      status: 'ready',
      rider: order.rider ?? {
        nameAr: 'حسن',
        nameEn: 'Hassan',
        assignedAt: new Date(this.now()).toISOString(),
      },
    }));
  }

  async list(query: OrdersListQuery): Promise<OrdersListPage> {
    const filtered = query.status?.length
      ? this.board.orders.filter((order) => query.status?.includes(order.status))
      : this.board.orders;
    const limit = query.limit ?? 20;
    const start = query.cursor ? Number(query.cursor) : 0;
    const page = sortNewestFirst(filtered).slice(start, start + limit);
    const nextIndex = start + limit;
    return {
      orders: page,
      nextCursor: nextIndex < filtered.length ? String(nextIndex) : null,
    };
  }

  private patch(orderNumber: string, update: (order: VendorOrder) => VendorOrder): VendorOrder {
    const target = this.board.orders.find((order) => order.number === orderNumber);
    if (!target) throw new Error(`unknown order ${orderNumber}`);
    const updated = update(target);
    this.board = {
      ...this.board,
      orders: this.board.orders.map((order) => (order.number === orderNumber ? updated : order)),
    };
    return updated;
  }

  private snapshot(): OrdersBoard {
    return {
      ...this.board,
      orders: sortNewestFirst(this.board.orders),
      serverTime: new Date(this.now()).toISOString(),
    };
  }
}

/** Composition root for the fixture build. */
export const ordersRepository: OrdersRepository = new MockOrdersRepository();
