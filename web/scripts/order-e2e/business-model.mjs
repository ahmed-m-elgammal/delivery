// One real order, every hand-off, and the money reconciled to the piaster.
//
// The question this answers is Ali's (Telegram 67088908): does one order prove
// the business model - a customer orders and checks out, a vendor accepts, a
// rider picks it up and collects the cash, the rider hands in, and the same
// money comes out the other end in the right hands. Every figure below is read
// back from the database after the app's own RPCs move it; nothing is assumed
// from the code. Where the numbers disagree, the gap and its size are printed
// and that report is the finding.
//
// This runs on the Supabase TEST project, on the same seed as the rest of the
// order e2e (tools/seed_order_e2e.sh), and its rows are removed by
// tools/cleanup_order_e2e.sh: the order and its ledger rows by customer, the
// settlement and its ledger row by rider. It places its own order so the
// reconciliation covers exactly one order and nothing from another leg.
//
// It does NOT settle the vendor. A vendor settlement is an account-level row
// with no order_id, and the cleanup knows how to remove only the rider's, so
// paying the vendor here would leave residue for the next run. The vendor's
// open receivable is reported instead, which is what the platform still holds.

import { PROMO, need } from './config.mjs';
import { errOf, req, rpc, signIn, table } from './http.mjs';
import { EARNING_KEYS, MONEY_KEYS, expectedLedgerRows, keysMentioning, reconcile } from './business-model-money.mjs';
import { report } from './report.mjs';

const num = (v) => Number(v ?? 0);

// ---- the journey ---------------------------------------------------------

// the real dependencies, and the seam a test replaces so the journey's own
// assertions can be run against a fake backend and shown to fail
const REAL_IO = () => ({ rpc, table, req, signIn, report });

export async function runBusinessModelJourney(
  { adminToken, customerToken, addressId, variantId },
  io = REAL_IO(),
) {
  const { rpc, table, req, signIn, report } = io;
  const riderToken = await signIn(need('E2E_RIDER_EMAIL'), need('E2E_RIDER_PASSWORD'));
  const vendorToken = await signIn(need('E2E_VENDOR_EMAIL'), need('E2E_VENDOR_PASSWORD'));
  const riderMe = await req('/auth/v1/user', { token: riderToken });
  const riderId = riderMe.data?.id ?? null;
  const opening = await rpc('rider_statement', { p_limit: 1, p_before: null }, riderToken);
  // the figures on the statement are all-time and earlier legs settle this same
  // rider, so every assertion below is a delta against this reading
  const at = {
    balance: num(opening.data?.balance),
    earned: num(opening.data?.earned),
    collected: num(opening.data?.collected),
    handedIn: num(opening.data?.handed_in),
    paidOut: num(opening.data?.paid_out),
  };
  const settlementsBefore = await table('settlements',
    `select=id&account_id=eq.${riderId}`, adminToken);
  const settlementsBeforeCount = (settlementsBefore.data || []).length;
  // not "opens at zero": this rider is settled by the earlier leg, and a journey
  // that demanded a zero would be asserting another leg's outcome, not its own
  report('BM0 the rider signs in and his account reads before this order',
    !!riderId && opening.status === 200,
    `http ${opening.status}, balance ${at.balance}, earned ${at.earned} all time, `
      + `handed_in ${at.handedIn}, ${settlementsBeforeCount} settlements already`);
  if (!riderId) return null;

  // 1. the customer orders and checks out
  // the same read leg A proves a customer can make of the menu
  const menu = await table('item_variants', `select=id,price&id=eq.${variantId}`, customerToken);
  const quote = await rpc('quote_cart', {
    p_address_id: null,
    p_lines: [{ variant_id: variantId, quantity: 1 }],
    p_fulfilment: 'delivery',
  }, customerToken);
  const placed = await rpc('place_order', {
    p_address_id: addressId,
    p_lines: [{ variant_id: variantId, quantity: 1 }],
    p_promo_code: PROMO,
    p_fulfilment: 'delivery',
  }, customerToken);
  const orderId = typeof placed.data === 'string' ? placed.data : null;
  report('BM1 the customer places the order with the promo at checkout',
    placed.status === 200 && !!orderId && quote.status === 200,
    `place http ${placed.status}${placed.status !== 200 ? ' ' + errOf(placed) : ''}, order ${orderId ?? 'none'}, `
      + `cart quoted fee ${quote.data?.delivery_fee}`);
  if (!orderId) return null;

  const orderRead = await table('orders', 'select=id,items_total,delivery_fee_total,discount_total,'
    + 'delivery_discount,total_payable,payment_method,promo_id,derived_status'
    + `&id=eq.${orderId}`, adminToken);
  const order = Array.isArray(orderRead.data) ? orderRead.data[0] : null;
  const customerRead = await table('orders',
    `select=items_total,delivery_fee_total,total_payable,payment_method&id=eq.${orderId}`, customerToken);
  const partRead = await table('order_parts', 'select=id,vendor_id,branch_id,status_code,fulfilment,'
    + 'delivery_mode,rider_id,items_total,vendor_discount,promo_discount,commission_pct'
    + `&order_id=eq.${orderId}`, adminToken);
  const part = Array.isArray(partRead.data) ? partRead.data[0] : null;
  const promo = order?.promo_id
    ? await table('promos', `select=code,funded_by,discount_type,value&id=eq.${order.promo_id}`, adminToken)
    : { data: [] };
  const promoRow = Array.isArray(promo.data) ? promo.data[0] : null;

  const items = num(order?.items_total);
  const fee = num(order?.delivery_fee_total);
  const discountTotal = num(order?.discount_total);
  const deliveryDiscount = num(order?.delivery_discount);
  const vendorDiscount = num(part?.vendor_discount);
  const promoDiscount = num(part?.promo_discount);
  const charged = num(order?.total_payable);
  const menuPrice = num(menu.data?.[0]?.price);

  report('BM2b the customer\'s own read of the order shows the same total he was charged',
    customerRead.status === 200 && num(customerRead.data?.[0]?.total_payable) === charged
      && num(customerRead.data?.[0]?.items_total) === items,
    `http ${customerRead.status}, customer sees total ${customerRead.data?.[0]?.total_payable} `
      + `(charged ${charged}), items ${customerRead.data?.[0]?.items_total}`);
  report('BM2 what the customer is charged is the menu price plus the quoted fee minus the discounts',
    charged === items + fee - discountTotal - vendorDiscount && items === menuPrice
      && fee === num(quote.data?.delivery_fee),
    `menu ${menuPrice}, items ${items}, fee ${fee} (quoted ${quote.data?.delivery_fee}), `
      + `promo ${promoDiscount} + delivery ${deliveryDiscount} (discount_total ${discountTotal}), `
      + `vendor discount ${vendorDiscount} -> charged ${charged}`);
  console.log(`   CHECKOUT: items ${items} + fee ${fee} - promo ${promoDiscount} - delivery ${deliveryDiscount} `
    + `- vendor ${vendorDiscount} = ${charged} piasters, ${order?.payment_method}, `
    + `promo ${promoRow?.code ?? 'none'} funded by ${promoRow?.funded_by ?? 'n/a'}`);

  // 2. the vendor sees the order before accepting, then accepts
  const board = await rpc('vendor_board', { p_branch_id: part?.branch_id }, vendorToken);
  const onBoard = JSON.stringify(board.data || {}).includes(part?.id ?? '');
  const card = await rpc('vendor_board_card', { p_part_id: part?.id }, vendorToken);
  const vendorCardKeys = keysMentioning(card.data, MONEY_KEYS);
  const vendorEarningKeys = keysMentioning(card.data, EARNING_KEYS);
  report('BM3 the vendor sees the order before accepting it', board.status === 200 && onBoard,
    `http ${board.status}, part ${onBoard ? 'on the board' : 'MISSING'}`);
  report('BM4 the vendor sees the item total, and no field says what it will be paid',
    card.status === 200 && num(card.data?.total_piasters) === items && vendorEarningKeys.length === 0,
    `http ${card.status}, total_piasters ${card.data?.total_piasters} (items ${items}), `
      + `money fields: ${vendorCardKeys.join(', ') || 'none'}; `
      + `earning-shaped fields: ${vendorEarningKeys.join(', ') || 'none'}`);

  const accept = await rpc('vendor_order_action', { p_part_id: part?.id, p_action: 'accept', p_prep_min: 10 }, vendorToken);
  const afterAccept = await table('orders', `select=derived_status&id=eq.${orderId}`, customerToken);
  const ready = await rpc('vendor_order_action', { p_part_id: part?.id, p_action: 'ready' }, vendorToken);
  const afterReady = await table('orders', `select=derived_status&id=eq.${orderId}`, customerToken);
  report('BM5 the vendor accepts and readies it, and the customer sees the status move',
    accept.status === 200 && ready.status === 200
      && ['accepted', 'preparing'].includes(afterAccept.data?.[0]?.derived_status)
      && afterReady.data?.[0]?.derived_status === 'ready',
    `accept http ${accept.status}${accept.status !== 200 ? ' ' + errOf(accept) : ''}, customer saw `
      + `${afterAccept.data?.[0]?.derived_status}; ready http ${ready.status}, customer saw `
      + `${afterReady.data?.[0]?.derived_status}`);

  // 3. the rider queue, and what the rider can see
  const beforeAssign = await rpc('rider_orders', {}, riderToken);
  const inQueueBefore = JSON.stringify(beforeAssign.data || {}).includes(part?.id ?? '');
  const assign = await rpc('admin_assign_rider', { p_order_id: orderId, p_rider_id: riderId }, adminToken);
  const afterAssign = await rpc('rider_orders', {}, riderToken);
  const cards = (afterAssign.data?.orders ?? []);
  const riderCard = cards.find((c) => c.part_id === part?.id) ?? null;
  const riderCardKeys = keysMentioning(riderCard, MONEY_KEYS);
  const riderEarningKeys = keysMentioning(riderCard, EARNING_KEYS);
  report('BM6 the order only reaches the rider once an admin assigns it', assign.status === 200
    && inQueueBefore === false && !!riderCard,
    `unassigned: in his queue ${inQueueBefore} (rider_orders lists only parts already his); `
      + `assign http ${assign.status}${assign.status !== 200 ? ' ' + errOf(assign) : ''}, `
      + `after: ${riderCard ? 'card present' : 'MISSING'}`);
  report('BM7 the rider sees the cash to collect, and no field tells him what he earns',
    num(riderCard?.cash_to_collect_piasters) === charged && riderEarningKeys.length === 0,
    `cash_to_collect ${riderCard?.cash_to_collect_piasters} (customer charged ${charged}), `
      + `items ${riderCard?.items_piasters}, fee ${riderCard?.delivery_fee_piasters}, `
      + `money fields: ${riderCardKeys.join(', ') || 'none'}; `
      + `earning-shaped fields: ${riderEarningKeys.join(', ') || 'none'}`);

  const vendorAfterAssign = await rpc('vendor_board_card', { p_part_id: part?.id }, vendorToken);
  report('BM8 after the assignment the vendor sees who is bringing it',
    !!vendorAfterAssign.data?.rider?.name,
    `rider on the vendor card: ${vendorAfterAssign.data?.rider?.name ?? 'none'}`);

  // 4. the rider walks it
  const seen = {};
  for (const action of ['picked_up', 'on_the_way', 'delivered']) {
    const r = await rpc('rider_order_action', { p_part_id: part?.id, p_action: action }, riderToken);
    const read = await table('orders', `select=derived_status&id=eq.${orderId}`, customerToken);
    seen[action] = read.data?.[0]?.derived_status ?? 'unread';
    report(`BM9 the rider marks ${action} and the customer sees it`,
      r.status >= 200 && r.status < 300 && seen[action] === action,
      `http ${r.status}${r.status >= 300 ? ' ' + errOf(r) : ''}, customer saw ${seen[action]}`);
  }

  // 5. the ledger the delivery wrote
  const ledger = await table('ledger_entries', 'select=entry_type,account_type,account_id,amount,part_id'
    + `&order_id=eq.${orderId}&order=entry_type`, adminToken);
  const rows = Array.isArray(ledger.data) ? ledger.data : [];
  const pctRead = part?.commission_pct == null
    ? await table('settings', 'select=value&key=eq.commission_pct', adminToken)
    : { data: [{ value: part.commission_pct }] };
  const commissionPct = num(pctRead.data?.[0]?.value);
  const expected = expectedLedgerRows({
    items, vendorDiscount, promoDiscount, fee, deliveryDiscount, commissionPct,
  });
  for (const e of expected) {
    const hits = rows.filter((r) => r.entry_type === e.entry_type);
    report(`BM10 ${e.entry_type} is exactly ${e.amount} on the ${e.account_type} account`,
      hits.length === 1 && num(hits[0].amount) === e.amount && hits[0].account_type === e.account_type,
      hits.length === 0 ? 'NO ROW WRITTEN'
        : hits.length > 1 ? `${hits.length} ROWS: ${hits.map((h) => h.amount).join(', ')}`
          : `row ${hits[0].amount} on ${hits[0].account_type}`);
  }
  const extra = rows.filter((r) => !expected.some((e) => e.entry_type === r.entry_type));
  report('BM11 nothing outside the fee rules was written for this order', extra.length === 0,
    extra.length ? extra.map((r) => `${r.entry_type}=${r.amount}`).join(', ') : `${rows.length} rows`);

  const byType = (t) => num(rows.find((r) => r.entry_type === t)?.amount);
  const vendorFoodDue = byType('vendor_food_due');
  const cashCollected = byType('cash_collected');
  const riderEarning = -byType('rider_earning');
  const platformFee = byType('platform_fee');
  const promoCost = byType('promo_cost');

  // 6. the rider's own screen reads the same money (the app's read path)
  const mid = await rpc('rider_statement', { p_limit: 30, p_before: null }, riderToken);
  const midBalance = num(mid.data?.balance);
  const earnedDelta = num(mid.data?.earned) - at.earned;
  const collectedDelta = num(mid.data?.collected) - at.collected;
  report('BM12 the rider\'s own statement shows the cash he is holding and what he earned',
    mid.status === 200 && midBalance - at.balance === cashCollected - riderEarning
      && earnedDelta === riderEarning && collectedDelta === cashCollected,
    `http ${mid.status}, balance ${midBalance} (opened ${at.balance}, cash ${cashCollected} `
      + `- earning ${riderEarning} = +${cashCollected - riderEarning}), `
      + `earned +${earnedDelta}, collected +${collectedDelta}, `
      + `handed_in ${mid.data?.handed_in} all time`);

  // 7. settlement: the rider hands in the cash, keeps his earning
  // the delta, not the all-time balance: earlier legs settle this same rider, so
  // a non-zero opening balance must not be mistaken for a reconciliation gap
  const handIn = midBalance - at.balance;
  const settle = handIn > 0
    ? await rpc('admin_settle', {
      p_type: 'rider', p_account: riderId, p_amount: handIn, p_note: 'e2e: business model journey',
    }, adminToken)
    : { status: 0, data: null };
  const after = await rpc('rider_statement', { p_limit: 30, p_before: null }, riderToken);
  const settlement = await table('settlements',
    `select=id,amount,account_id&account_id=eq.${riderId}&order=id.desc`, adminToken);
  const settlementRows = Array.isArray(settlement.data) ? settlement.data : [];
  const handedInDelta = num(after.data?.handed_in) - num(mid.data?.handed_in);
  const earnedAfter = num(after.data?.earned) - at.earned;
  report('BM13 the rider hands in the cash and keeps his earning',
    settle.status === 200 && num(after.data?.balance) === at.balance
      && handedInDelta === handIn && earnedAfter === riderEarning
      && settlementRows.length === settlementsBeforeCount + 1
      && num(settlementRows[0]?.amount) === handIn,
    `settle http ${settle.status}${settle.status !== 200 ? ' ' + errOf(settle) : ''}, handed in ${handIn}, `
      + `statement balance now ${after.data?.balance}, handed_in +${handedInDelta}, `
      + `earned +${earnedAfter}, settlements ${settlementsBeforeCount} -> ${settlementRows.length} `
      + `(newest ${settlementRows[0]?.amount})`);

  // 8. the deliverable: one order, every piaster accounted for
  const result = reconcile({
    charged, cashCollected, vendorFoodDue, riderEarning, platformFee, promoCost, handIn,
  });
  console.log('   RECONCILE (piasters):');
  console.log(`     customer paid          ${String(charged).padStart(7)}`);
  console.log(`     = vendor food          ${String(vendorFoodDue).padStart(7)}`);
  console.log(`     + rider earning        ${String(riderEarning).padStart(7)}`);
  console.log(`     + platform cut         ${String(platformFee).padStart(7)}`);
  console.log(`     + promo the platform funded ${String(promoCost).padStart(3)}`);
  console.log(`     residual               ${String(result.residual).padStart(7)}`);
  console.log(`     cash the rider took    ${String(cashCollected).padStart(7)}`
    + ` = earning ${riderEarning} + handed in ${handIn}, residual ${result.cashResidual}`);
  console.log(`     cash taken vs charged  ${String(result.chargeVsCash).padStart(7)}`);
  report('BM14 ONE ORDER RECONCILES: the customer\'s money is exactly the vendor\'s food, the rider\'s '
    + 'earning, the platform\'s cut and the promo it funded', result.ok,
    result.ok ? `${charged} piasters, residual 0, no money created or lost`
      : `GAP: paid minus parts = ${result.residual}, cash minus (earning + hand-in) = `
        + `${result.cashResidual}, cash taken minus charged = ${result.chargeVsCash}`);
  report('BM15 the vendor is still owed its food share: the platform holds it, unsettled here',
    vendorFoodDue > 0,
    `vendor_food_due ${vendorFoodDue} open (a vendor settlement is account-level and the cleanup `
      + 'removes only the rider\'s, so this journey leaves it unsettled on purpose)');

  return { orderId, charged, vendorFoodDue, riderEarning, platformFee, promoCost, cashCollected, handIn, result };
}
