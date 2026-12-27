// Fixture-backed implementation of OrdersRepository. It behaves like the
// Realtime source: one snapshot on connect, then pushes individual orders.
// Nothing here polls; swapping in the Supabase repository is a one-line change
// in the composition root (see docs/dashboard-realtime.md).
import type {
  BoardQuery,
  OrdersRepository,
  OrdersRealtimeHandlers,
} from '../domain/orders-repository';
import type { OrderDay } from '../domain/history';
import { historyState } from '../domain/history';
import type { OrdersBoard, VendorOrder, VendorStep } from '../domain/types';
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

  async accept(partId: string): Promise<VendorOrder> {
    return this.patch(partId, (order) => ({
      ...order,
      status: 'preparing',
      acceptDeadlineAt: null,
      scheduledFor: null,
      acceptedAt: new Date(this.now()).toISOString(),
      prepMinutes: vendorSettings.defaultPrepMinutes,
    }));
  }

  async reject(partId: string): Promise<void> {
    this.board = {
      ...this.board,
      orders: this.board.orders.filter((order) => order.partId !== partId),
    };
  }

  async markReady(partId: string): Promise<VendorOrder> {
    return this.patch(partId, (order) => ({
      ...order,
      status: 'ready',
      rider: order.rider ?? {
        nameAr: 'حسن',
        nameEn: 'Hassan',
        assignedAt: new Date(this.now()).toISOString(),
      },
    }));
  }

  async advance(partId: string, step: VendorStep): Promise<VendorOrder> {
    const terminal = step === 'collected' || step === 'delivered';
    const updated = this.patch(partId, (order) => ({
      ...order,
      statusCode: step,
      // picked_up and on_the_way are in flight; the last step leaves the board
      status: step === 'picked_up' ? 'out' : order.status,
    }));
    if (terminal) {
      this.board = {
        ...this.board,
        orders: this.board.orders.filter((order) => order.partId !== partId),
      };
    }
    return updated;
  }

  async history(_branchId: string, day: string): Promise<OrderDay> {
    // The demo has no past days: today's board is the day, and the reconcile
    // is computed with the same rules the server uses.
    const rows = sortNewestFirst(this.board.orders)
      .filter((order) => order.placedAt.slice(0, 10) === day)
      .map((order) => {
        const state = historyState(order.statusCode);
        const vendorCash = order.fulfilment === 'pickup' || order.deliveryMode === 'own_riders';
        return {
          partId: order.number,
          number: order.number,
          statusCode: order.statusCode,
          state,
          fulfilment: order.fulfilment,
          deliveryMode: order.deliveryMode,
          totalPiasters: order.totalPiasters,
          placedAt: order.placedAt,
          closedAt: null,
          itemCount: order.itemCount,
          customerName: order.customer?.name ?? null,
          note: order.note ?? null,
          cashHolder: (vendorCash ? 'vendor' : 'rider') as 'vendor' | 'rider',
        };
      });
    const done = rows.filter((row) => row.state === 'done');
    const sum = (list: typeof rows) => list.reduce((total, row) => total + row.totalPiasters, 0);
    return {
      day,
      rows,
      totals: {
        orders: rows.length,
        soldPiasters: sum(rows.filter((row) => row.state !== 'lost')),
        openPiasters: sum(rows.filter((row) => row.state !== 'done' && row.state !== 'lost')),
        collectedPiasters: sum(done),
        pickupPiasters: sum(done.filter((row) => row.fulfilment === 'pickup')),
        ownRiderPiasters: sum(done.filter((row) => row.deliveryMode === 'own_riders')),
        platformPiasters: sum(done.filter((row) => row.deliveryMode === 'platform_riders')),
        lostPiasters: sum(rows.filter((row) => row.state === 'lost')),
        cancelled: rows.filter((row) => row.statusCode === 'cancelled').length,
        rejected: rows.filter((row) => row.statusCode === 'rejected').length,
      },
      serverTime: new Date(this.now()).toISOString(),
    };
  }

  private patch(partId: string, update: (order: VendorOrder) => VendorOrder): VendorOrder {
    const target = this.board.orders.find((order) => order.partId === partId);
    if (!target) throw new Error(`unknown order ${partId}`);
    const updated = update(target);
    this.board = {
      ...this.board,
      orders: this.board.orders.map((order) => (order.partId === partId ? updated : order)),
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
