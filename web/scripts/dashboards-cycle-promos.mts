// Promo legs of the dashboards cycle: the admin creates a platform code in the
// admin dashboard (0067), the customer prices it on the cart with the app's own
// call (0044 price_cart_promo), places the order with it through place_order,
// the vendor board shows the order at the vendor's own money, and the admin
// sees the discount on the promo list and on the order card.
//
// Every expectation is read back from the test project through the dashboards'
// own repositories. Discounts are the server's numbers only (0028 splits
// vendor_discount from promo_discount), so nothing here recomputes money.
//
// Codes it makes carry the CY- prefix, and tools/cleanup_dash_cycle.sh removes
// them after the run.
import type { SupabaseClient } from '@supabase/supabase-js';
import {
  createSupabasePromosRepository,
  PromosError,
} from '../src/features/admin-promos/data/promos-repository.ts';
import { validateDraft, type PromoDraft } from '../src/features/admin-promos/domain/promos.ts';
import { createSupabaseOrdersRepository } from '../src/features/orders/data/supabase-orders-repository.ts';
import { addDays, cairoDayIso } from '../src/features/hours/domain/hours.ts';
import { withBusyRetry } from './dashboards-cycle-busy.mts';

export interface PromoLegContext {
  admin: SupabaseClient;
  vendor: SupabaseClient;
  customer: SupabaseClient;
  vendorId: string;
  branchId: string;
  report: (step: string, ok: boolean, observed: string) => void;
  later: (step: string, why: string) => void;
}

const errOf = (e: { code?: string; message?: string } | null) =>
  e ? `${e.code ?? '?'} ${e.message ?? ''}`.trim() : 'none';
const failureOf = (e: unknown) =>
  e instanceof PromosError ? e.code : `raw ${(e as Error)?.message ?? 'error'}`;
const isMissing = (e: unknown) =>
  /could not find the function|PGRST202|42883/i.test(String((e as Error)?.message ?? ''));

const today = () => cairoDayIso(Date.now());
const codeFor = (tag: string) => `CY-${tag}-${Date.now().toString(36).toUpperCase()}`;

interface OrderMoney {
  items_total: number;
  delivery_fee_total: number;
  delivery_discount: number;
  discount_total: number;
  total_payable: number;
  promo_id: string | null;
}
interface PartMoney {
  id: string;
  items_total: number;
  vendor_discount: number;
  promo_discount: number;
}

export async function runPromoLegs(ctx: PromoLegContext): Promise<void> {
  const { report, later } = ctx;
  const promos = createSupabasePromosRepository(ctx.admin);

  // A missing 0067 is a later migration, not a failure of this run.
  const probe = await promos.list().then(() => null, (e: unknown) => e);
  if (probe && isMissing(probe)) {
    later('20-28 promos', 'admin_promos_list is not applied on this project yet (0067)');
    return;
  }
  if (probe) {
    report('20 admin reads the promo list', false, `error ${failureOf(probe)}`);
    return;
  }

  const address = await ctx.customer
    .from('addresses')
    .select('id')
    .is('deleted_at', null)
    .order('is_default', { ascending: false })
    .limit(1)
    .maybeSingle();
  const addressId = (address.data as { id: string } | null)?.id ?? '';
  const variants = await ctx.customer
    .from('item_variants')
    .select('id, price, items!inner(vendor_id)')
    .eq('items.vendor_id', ctx.vendorId)
    .limit(2);
  const variantRows = (variants.data ?? []) as { id: string; price: number }[];
  const lines = variantRows.map((v) => ({ variant_id: v.id, quantity: 1 }));
  const lineTotal = variantRows.reduce((n, v) => n + Number(v.price), 0);
  if (!addressId || lines.length !== 2 || lineTotal <= 0) {
    report('20 the customer has an address and a two line cart', false,
      `address ${!!addressId}, lines ${lines.length}, line total ${lineTotal}, error ${errOf(variants.error)}`);
    return;
  }

  const draft = (over: Partial<PromoDraft>): PromoDraft => ({
    id: null,
    code: '',
    appliesTo: 'products',
    discountType: 'percent',
    value: '',
    maxDiscount: '',
    totalLimit: '',
    startDay: today(),
    endDay: addDays(today(), 29),
    reuseMode: 'single_use',
    ...over,
  });

  const priceCart = async (code: string, deliveryFee: number) =>
    ctx.customer.rpc('price_cart_promo', {
      p_code: code,
      p_items: [{ vendor_id: ctx.vendorId, line_total: lineTotal }],
      p_delivery_fee: deliveryFee,
    });
  const placeWith = async (code: string) =>
    withBusyRetry('place_order with a promo code', () =>
      ctx.customer.rpc('place_order', {
        p_address_id: addressId,
        p_lines: lines,
        p_promo_code: code,
        p_fulfilment: 'delivery',
      }),
    );
  const moneyOf = async (orderId: string) => {
    const order = await ctx.customer
      .from('orders')
      .select('items_total, delivery_fee_total, delivery_discount, discount_total, total_payable, promo_id')
      .eq('id', orderId)
      .maybeSingle();
    const parts = await ctx.customer
      .from('order_parts')
      .select('id, items_total, vendor_discount, promo_discount')
      .eq('order_id', orderId);
    return {
      order: (order.data ?? null) as OrderMoney | null,
      parts: ((parts.data ?? []) as PartMoney[]),
      error: errOf(order.error),
    };
  };

  // 20. admin creates a 10 percent products code in the dashboard
  const percentCode = codeFor('P10');
  const percentDraft = draft({ code: percentCode, value: '10' });
  const invalid = validateDraft(percentDraft);
  let created = 'none';
  try {
    await promos.save(percentDraft);
    created = 'saved';
  } catch (e) {
    created = failureOf(e);
  }
  const listed = (await promos.list().catch(() => [])).find((p) => p.code === percentCode);
  report(
    '20 admin creates a 10 percent platform code and it is live with no uses yet',
    created === 'saved' && invalid === null && listed?.state === 'live' && listed?.uses === 0,
    `saved ${created}, form check ${invalid ?? 'clean'}, state ${listed?.state ?? 'missing'}, uses ${listed?.uses ?? 'n/a'}`,
  );
  if (!listed) {
    report('21 the customer can price the new code at checkout', false, 'no promo row to price');
    return;
  }

  // 21. the customer's checkout prices the code with the app's own call
  const priced = await priceCart(percentCode, 0);
  const price = (priced.data ?? {}) as Record<string, unknown>;
  const expectedProducts = Math.round((lineTotal * 10) / 100);
  report(
    '21 the customer prices the code at checkout and gets the server discount',
    price.valid === true && Number(price.discount_products) === expectedProducts,
    `valid ${String(price.valid)}, products discount ${String(price.discount_products)} (expected ${expectedProducts}), error ${errOf(priced.error)}`,
  );

  // 22. the customer places the order with the code
  const placed = await placeWith(percentCode);
  const percentOrderId = (placed.data as string | null) ?? '';
  report('22 the customer places the order with the code', !!percentOrderId,
    `order ${!!percentOrderId}, error ${errOf(placed.error)}`);
  if (!percentOrderId) return;
  const percentMoney = await moneyOf(percentOrderId);
  const po = percentMoney.order;
  const promoParts = percentMoney.parts.reduce((n, p) => n + Number(p.promo_discount), 0);
  const vendorParts = percentMoney.parts.reduce((n, p) => n + Number(p.vendor_discount), 0);
  report(
    '23 the order carries the discount and the payable matches it',
    !!po &&
      Number(po.discount_total) === expectedProducts &&
      Number(po.total_payable) === Number(po.items_total) + Number(po.delivery_fee_total) - Number(po.discount_total) &&
      !!po.promo_id,
    `discount ${po?.discount_total} (expected ${expectedProducts}), items ${po?.items_total}, fee ${po?.delivery_fee_total}, payable ${po?.total_payable}, promo set ${!!po?.promo_id}, error ${percentMoney.error}`,
  );
  report(
    '24 the platform discount sits on the part as promo_discount and is not taken off the vendor',
    promoParts === expectedProducts && vendorParts === 0 &&
      percentMoney.parts.every((p) => Number(p.items_total) === lineTotal),
    `promo_discount ${promoParts}, vendor_discount ${vendorParts}, part items ${percentMoney.parts.map((p) => p.items_total).join(',')}`,
  );

  // 25. the vendor board shows the order at the vendor's own money
  const board = createSupabaseOrdersRepository(ctx.vendor);
  const snapshot = await board.loadBoard({ vendorId: ctx.vendorId, branchId: ctx.branchId }).catch(() => null);
  const partId = percentMoney.parts[0]?.id ?? '';
  const card = snapshot?.orders.find((o) => o.partId === partId);
  report(
    '25 the vendor board shows the order at the items total, not the discounted payable',
    !!card && card.totalPiasters === lineTotal,
    card ? `card ${card.number} total ${card.totalPiasters} (items ${lineTotal}, customer paid ${po?.total_payable})` : 'no card on the vendor board',
  );

  // 26. the admin sees the discount: the promo row counts it, the order card
  // shows the discounted total
  const afterUse = (await promos.list().catch(() => [])).find((p) => p.code === percentCode);
  report(
    '26 the admin promo list shows one use and the piasters the code gave away',
    afterUse?.uses === 1 && afterUse?.discountGiven === expectedProducts,
    `uses ${afterUse?.uses ?? 'n/a'}, given ${afterUse?.discountGiven ?? 'n/a'} (expected ${expectedProducts})`,
  );
  const page = await ctx.admin.rpc('admin_orders_page', { p_status: null, p_cursor: null, p_size: 50 });
  const rows = ((page.data as { rows?: Record<string, unknown>[] } | null)?.rows ?? []);
  const adminCard = rows.find((r) => r.id === percentOrderId);
  report(
    '27 the admin order card shows the discounted total the customer paid',
    !!adminCard && Number(adminCard.totalPiasters) === Number(po?.total_payable),
    adminCard
      ? `card total ${adminCard.totalPiasters}, payable ${po?.total_payable}, discount field ${'discountTotal' in adminCard || 'discountPiasters' in adminCard ? 'present' : 'absent from the card'}`
      : `order not in the admin page (error ${errOf(page.error)})`,
  );

  // 28. a single use code cannot be used twice, and the refusal places nothing
  const before = await ctx.customer.from('orders').select('id', { count: 'exact', head: true });
  const second = await placeWith(percentCode);
  const after = await ctx.customer.from('orders').select('id', { count: 'exact', head: true });
  report(
    '28 the same single use code is refused the second time and no order is left behind',
    /promo_already_used/.test(second.error?.message ?? '') && (after.count ?? 0) === (before.count ?? 0),
    `error ${errOf(second.error)}, orders before ${before.count} after ${after.count}`,
  );

  // 29. switching the code off in the admin dashboard stops it at the cart
  const off = await promos.setActive(listed.id, false).then(() => 'off', failureOf);
  const pricedOff = await priceCart(percentCode, 0);
  const offBody = (pricedOff.data ?? {}) as Record<string, unknown>;
  await promos.setActive(listed.id, true).catch(() => undefined);
  report(
    '29 a code switched off in the admin dashboard is refused at the cart',
    off === 'off' && offBody.valid === false,
    `switch ${off}, valid ${String(offBody.valid)}, error key ${String(offBody.error ?? 'none')}`,
  );

  // 30. free delivery: the fee the first order was charged comes off in full
  const fee = Number(po?.delivery_fee_total ?? 0);
  const freeCode = codeFor('FREE');
  const freeDraft = draft({ code: freeCode, discountType: 'free_delivery', appliesTo: 'delivery_fee', value: '' });
  const freeSaved = await promos.save(freeDraft).then(() => 'saved', failureOf);
  const freePriced = await priceCart(freeCode, fee);
  const freePrice = (freePriced.data ?? {}) as Record<string, unknown>;
  report(
    '30 a free delivery code prices the whole fee at the cart',
    freeSaved === 'saved' && fee > 0 && Number(freePrice.discount_delivery) === fee,
    `saved ${freeSaved}, fee ${fee}, delivery discount ${String(freePrice.discount_delivery)}, error ${errOf(freePriced.error)}`,
  );
  const freeOrder = await placeWith(freeCode);
  const freeOrderId = (freeOrder.data as string | null) ?? '';
  const freeMoney = freeOrderId ? await moneyOf(freeOrderId) : null;
  report(
    '31 the free delivery order charges no fee and still pays the vendor in full',
    !!freeMoney?.order &&
      Number(freeMoney.order.delivery_discount) === fee &&
      Number(freeMoney.order.total_payable) === Number(freeMoney.order.items_total) &&
      freeMoney.parts.every((p) => Number(p.items_total) === lineTotal),
    freeMoney?.order
      ? `fee ${freeMoney.order.delivery_fee_total}, fee discount ${freeMoney.order.delivery_discount}, payable ${freeMoney.order.total_payable}, items ${freeMoney.order.items_total}, error ${errOf(freeOrder.error)}`
      : `no order, error ${errOf(freeOrder.error)}`,
  );

  // 32. a use limit stops the code once it is reached
  const limitCode = codeFor('LIM');
  const limitSaved = await promos
    .save(draft({ code: limitCode, discountType: 'fixed', value: '5', totalLimit: '1', reuseMode: 'reusable_until_expiry' }))
    .then(() => 'saved', failureOf);
  const limitOrder = await placeWith(limitCode);
  const limitOrderId = (limitOrder.data as string | null) ?? '';
  const limitAgain = await priceCart(limitCode, fee);
  const limitBody = (limitAgain.data ?? {}) as Record<string, unknown>;
  report(
    '32 a code with one use left works once and then reads exhausted',
    limitSaved === 'saved' && !!limitOrderId && limitBody.valid === false && limitBody.error === 'exhausted',
    `saved ${limitSaved}, first order ${!!limitOrderId}, second read valid ${String(limitBody.valid)} key ${String(limitBody.error ?? 'none')}, error ${errOf(limitOrder.error)}`,
  );
}
