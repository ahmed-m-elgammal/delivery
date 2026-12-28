// Legs G and H: the rider money path, and an admin cancel after a rider is
// assigned. Lifted out of order-e2e.mjs to stay under the file cap; the entry
// point calls runRiderMoneyLegs and nothing else here is imported by it.

import { PROMO, need } from './config.mjs';
import { errOf, req, rpc, signIn, table } from './http.mjs';
import { report } from './report.mjs';

// ctx: { orderId, adminToken, customerToken, addressId, variantId }
export async function runRiderMoneyLegs({ orderId, adminToken, customerToken: customer, addressId, variantId }) {
  // ======================================================== G. rider money leg
  // The money path never ran before this leg. Nothing in the repo drove a part
  // through picked_up / on_the_way / delivered as the rider who holds it, so the
  // trigger in 0060 and record_delivery_ledger in 0028 were only ever reached by
  // tests that call the function directly. Here the app's own RPCs drive the
  // states and the ledger is checked by reading its rows.
  //
  // Every amount below is derived from the order row and the settings row, then
  // compared to the row the database wrote, so a code path that writes nothing,
  // or writes twice, fails loudly instead of printing a plausible number.
  const riderToken = await signIn(need('E2E_RIDER_EMAIL'), need('E2E_RIDER_PASSWORD'));
  const riderMe = await req('/auth/v1/user', { token: riderToken });
  const riderId = riderMe.data?.id ?? null;
  report('G1 the seeded rider signs in and the auth server returns his id', riderMe.status === 200 && !!riderId,
    `http ${riderMe.status}, id ${riderId ? riderId : 'missing'}`);

  if (riderId) {
    // G2 proves the precondition the fee rules depend on before any amount is
    // asserted: a platform-rider delivery part, and a promo the platform funds.
    const pre = await table('orders', 'select=delivery_fee_total,delivery_discount,promo_id,'
      + 'order_parts(id,status_code,fulfilment,delivery_mode,rider_id,items_total,vendor_discount,promo_discount,commission_pct)'
      + `&id=eq.${orderId}`, adminToken);
    const preRow = Array.isArray(pre.data) ? pre.data[0] : null;
    const prePart = preRow?.order_parts?.[0];
    const promo = await table('promos', `select=code,funded_by&code=eq.${PROMO}`, adminToken);
    const promoRow = Array.isArray(promo.data) ? promo.data[0] : null;
    report('G2 FIXTURE PRECONDITION: the part is a platform-rider delivery and the promo is platform-funded',
      prePart?.fulfilment === 'delivery' && prePart?.delivery_mode === 'platform_riders'
        && !!preRow?.promo_id && promoRow?.funded_by === 'platform',
      `fulfilment ${prePart?.fulfilment}, delivery_mode ${prePart?.delivery_mode}, `
        + `promo_id ${preRow?.promo_id ?? 'null'}, promo ${promoRow?.code} funded_by ${promoRow?.funded_by}`);

    const assign = await rpc('admin_assign_rider', { p_order_id: orderId, p_rider_id: riderId }, adminToken);
    const afterAssign = await table('order_parts', `select=id,status_code,rider_id&id=eq.${prePart?.id}`, adminToken);
    const assignedPart = Array.isArray(afterAssign.data) ? afterAssign.data[0] : null;
    report('G3 the admin assigns the rider and the part row carries his id',
      assign.status === 200 && assignedPart?.rider_id === riderId,
      `assign http ${assign.status}${assign.status !== 200 ? ' ' + errOf(assign) : ''}, `
        + `part rider_id ${assignedPart?.rider_id === riderId ? 'is the rider' : String(assignedPart?.rider_id)}`);

    // the rider walks the three steps the app offers him, reading the part row
    // after each one instead of trusting the call's return
    for (const [i, action] of ['picked_up', 'on_the_way', 'delivered'].entries()) {
      const r = await rpc('rider_order_action', { p_part_id: prePart?.id, p_action: action }, riderToken);
      const read = await table('order_parts', `select=id,status_code,rider_id&id=eq.${prePart?.id}`, adminToken);
      const row = Array.isArray(read.data) ? read.data[0] : null;
      report(`G4.${i + 1} the rider marks ${action} and the part row says ${action}`,
        r.status >= 200 && r.status < 300 && row?.status_code === action,
        `http ${r.status}${r.status >= 300 ? ' ' + errOf(r) : ''}, part ${row?.status_code}, `
          + `rider ${row?.rider_id === riderId ? 'kept' : String(row?.rider_id)}`);
    }

    const delivered = await table('orders', `select=derived_status,order_parts(status_code)&id=eq.${orderId}`, adminToken);
    const dRow = Array.isArray(delivered.data) ? delivered.data[0] : null;
    report('G5 the order itself reads delivered', dRow?.derived_status === 'delivered' && dRow?.order_parts?.[0]?.status_code === 'delivered',
      `derived ${dRow?.derived_status}, part ${dRow?.order_parts?.[0]?.status_code}`);

    const ledger = await table('ledger_entries',
      `select=entry_type,account_type,account_id,amount,part_id,order_id&order_id=eq.${orderId}&order=entry_type`, adminToken);
    const rows = Array.isArray(ledger.data) ? ledger.data : [];
    report('G6 the ledger rows for the delivered order are readable', ledger.status === 200 && rows.length > 0,
      `http ${ledger.status}${ledger.status !== 200 ? ' ' + errOf(ledger) : ''}, ${rows.length} rows`);
    console.log('   ledger_entries written by the delivered step:');
    for (const r of rows) {
      console.log(`     ${String(r.entry_type).padEnd(16)} ${String(r.account_type).padEnd(9)} ${String(r.amount).padStart(7)}`
        + `  account ${String(r.account_id).slice(0, 8)}  part ${r.part_id ? String(r.part_id).slice(0, 8) : '-'}`);
    }

    // the numbers the fee rules give, from the order row and the settings row
    const fee = Number(preRow?.delivery_fee_total ?? 0);
    const delDisc = Number(preRow?.delivery_discount ?? 0);
    const itemsAmt = Number(prePart?.items_total ?? 0);
    const vendorDisc = Number(prePart?.vendor_discount ?? 0);
    const promoDisc = Number(prePart?.promo_discount ?? 0);
    const pctSetting = await table('settings', 'select=key,value&key=eq.commission_pct', adminToken);
    const pct = Number(prePart?.commission_pct ?? pctSetting.data?.[0]?.value ?? 25);
    const commission = Math.round((Math.round(fee) * pct) / 100);
    const expected = [
      { type: 'vendor_food_due', account: 'vendor', amount: itemsAmt - vendorDisc },
      { type: 'cash_collected', account: 'rider', amount: itemsAmt - vendorDisc - promoDisc + fee - delDisc },
      { type: 'rider_earning', account: 'rider', amount: -(fee - commission) },
      { type: 'platform_fee', account: 'platform', amount: commission },
    ];
    // 0028 writes the promo cost only when there is one to write, so the
    // expectation follows the same guard instead of demanding a zero row
    if (promoDisc + delDisc > 0) expected.push({ type: 'promo_cost', account: 'platform', amount: -(promoDisc + delDisc) });
    console.log(`   fee rules: items ${itemsAmt} - vendor_discount ${vendorDisc} = ${itemsAmt - vendorDisc}; `
      + `cash ${itemsAmt - vendorDisc - promoDisc} + fee ${fee} - delivery_discount ${delDisc}; `
      + `commission = round(round(${fee}) x ${pct}%) = ${commission}`);
    for (const e of expected) {
      const hits = rows.filter((r) => r.entry_type === e.type);
      const ok = hits.length === 1 && Number(hits[0].amount) === e.amount && hits[0].account_type === e.account;
      report(`G7 ${e.type} is exactly ${e.amount} on the ${e.account} account`, ok,
        hits.length === 0 ? 'NO ROW WRITTEN'
          : hits.length > 1 ? `${hits.length} ROWS WRITTEN: ${hits.map((h) => h.amount).join(', ')}`
          : `row ${hits[0].amount} on ${hits[0].account_type}`);
    }
    const extra = rows.filter((r) => !expected.some((e) => e.type === r.entry_type));
    report('G8 nothing outside the fee rules was written to the ledger', extra.length === 0,
      extra.length ? extra.map((r) => `${r.entry_type}=${r.amount}`).join(', ') : `${rows.length} rows, all accounted for`);

    // the cash the rider holds, from the rows: cash_collected + rider_earning
    const riderRows = rows.filter((r) => r.account_type === 'rider' && r.account_id === riderId);
    const held = riderRows.reduce((n, r) => n + Number(r.amount), 0);
    const settleBefore = await table('settlements', `select=id,amount&account_id=eq.${riderId}`, adminToken);
    report('G9 no settlement exists for the rider before the admin hands the cash over',
      settleBefore.status === 200 && (settleBefore.data || []).length === 0,
      `http ${settleBefore.status}, ${(settleBefore.data || []).length} rows, cash held ${held}`);
    const settle = await rpc('admin_settle', { p_type: 'rider', p_account: riderId, p_amount: held, p_note: 'e2e: rider cash for the delivered order' }, adminToken);
    const settleAfter = await table('settlements', `select=id,account_type,account_id,amount,note&account_id=eq.${riderId}`, adminToken);
    const sRows = Array.isArray(settleAfter.data) ? settleAfter.data : [];
    report('G10 the admin settles the rider and a settlements row carries the amount',
      settle.status === 200 && sRows.length === 1 && Number(sRows[0].amount) === held,
      `settle http ${settle.status}${settle.status !== 200 ? ' ' + errOf(settle) : ''}, ${sRows.length} rows: ${sRows.map((r) => r.amount).join(', ')} vs held ${held}`);
    const ledgerAfter = await table('ledger_entries', `select=entry_type,amount&account_type=eq.rider&account_id=eq.${riderId}`, adminToken);
    const heldAfter = (ledgerAfter.data || []).reduce((n, r) => n + Number(r.amount), 0);
    report('G11 the settlement leaves the rider holding nothing', heldAfter === 0, `cash held now ${heldAfter}`);

    // ====================================================== H. cancel after assignment
    // The question this leg answers: with a rider already assigned, does an admin
    // cancel release the rider, leave the money rows consistent, and strand a fee?
    const place3 = await rpc('place_order', { p_address_id: addressId, p_lines: [{ variant_id: variantId, quantity: 1 }], p_promo_code: null, p_fulfilment: 'delivery' }, customer);
    const order3 = typeof place3.data === 'string' ? place3.data : null;
    if (order3) {
      const p3 = await table('order_parts', `select=id,status_code,rider_id,fulfilment,delivery_mode&order_id=eq.${order3}`, adminToken);
      const part3 = Array.isArray(p3.data) ? p3.data[0] : null;
      // hoisted so H1 and H4 read the same id, and so neither can pass on a
      // part that is not there: String.includes('') is true, which would let a
      // missing part count as "on the rider's list"
      const partId3 = part3?.id ?? null;
      // the vendor readies it first, so the rider is picking up food that exists
      const v3 = await signIn(need('E2E_VENDOR_EMAIL'), need('E2E_VENDOR_PASSWORD'));
      await rpc('vendor_order_action', { p_part_id: part3?.id, p_action: 'accept', p_prep_min: 10 }, v3);
      await rpc('vendor_order_action', { p_part_id: part3?.id, p_action: 'ready' }, v3);
      const a3 = await rpc('admin_assign_rider', { p_order_id: order3, p_rider_id: riderId }, adminToken);
      // the worst case for the question: the rider has the food in hand
      const pickup3 = await rpc('rider_order_action', { p_part_id: part3?.id, p_action: 'picked_up' }, riderToken);
      const riderListBefore = await rpc('rider_orders', {}, riderToken);
      const onListBefore = Boolean(partId3) && JSON.stringify(riderListBefore.data || {}).includes(partId3);
      const ledgerBefore = await table('ledger_entries', `select=id&order_id=eq.${order3}`, adminToken);
      const settleBefore2 = await table('settlements', `select=id&account_id=eq.${riderId}`, adminToken);
      report('H1 a third order is readied, assigned to the rider, and picked up before the cancel',
        a3.status === 200 && pickup3.status >= 200 && pickup3.status < 300 && onListBefore,
        `assign http ${a3.status}${a3.status !== 200 ? ' ' + errOf(a3) : ''}, `
          + `pickup http ${pickup3.status}${pickup3.status >= 300 ? ' ' + errOf(pickup3) : ''}, `
          + `on the rider's own list: ${onListBefore} (part ${partId3 ? 'found' : 'MISSING'})`);

      // 0313 refuses this cancel on purpose. The bag is in the rider's hands and
      // the customer's cash is about to be, and a cancel writes no ledger row for
      // either: it would leave the trip he earned, the cash he is carrying and
      // the shop's food with nobody paying them. The door for that state is the
      // refusal (0214), not the cancel. So this leg asserts the refusal itself:
      // the code, and that the order and the part are exactly where they were.
      const cancel3 = await rpc('admin_cancel_order', { p_order_id: order3, p_reason: 'e2e: cancel after rider assignment' }, adminToken);
      const after3 = await table('orders', `select=derived_status,cancelled_at,cancel_reason,order_parts(id,status_code,rider_id)&id=eq.${order3}`, adminToken);
      const row3 = Array.isArray(after3.data) ? after3.data[0] : null;
      const part3After = row3?.order_parts?.[0];
      const refusal3 = errOf(cancel3);
      report('H2 the admin cancel is refused while the rider holds the bag: past_pickup, and nothing is cancelled',
        cancel3.status === 400 && String(refusal3).includes('admin_orders:past_pickup')
          && row3?.derived_status !== 'cancelled' && row3?.cancelled_at === null
          && row3?.cancel_reason === null
          && part3After?.status_code === 'picked_up' && part3After?.rider_id === riderId,
        `cancel http ${cancel3.status} (${refusal3}), order ${row3?.derived_status}, `
          + `cancelled_at ${row3?.cancelled_at === null ? 'null' : String(row3?.cancelled_at)}, `
          + `reason ${JSON.stringify(row3?.cancel_reason)}, part ${part3After?.status_code}, `
          + `rider ${part3After?.rider_id === riderId ? 'still on it' : String(part3After?.rider_id)}`);

      const ledgerAfter3 = await table('ledger_entries', `select=id,entry_type,amount&order_id=eq.${order3}`, adminToken);
      const settleAfter3 = await table('settlements', `select=id,amount&account_id=eq.${riderId}`, adminToken);
      const l3 = (ledgerAfter3.data || []).length;
      const s3 = (settleAfter3.data || []).length;
      report('H3 the refused cancel writes no ledger row and no settlement row for that order',
        l3 === (ledgerBefore.data || []).length && s3 === (settleBefore2.data || []).length,
        `ledger rows for the order ${l3} (was ${(ledgerBefore.data || []).length}), `
          + `settlements for the rider ${s3} (was ${(settleBefore2.data || []).length})`);

      // the rider's own list is what "released" means for him: rider_orders()
      // drops every part whose step is terminal (0084), so a cancelled part
      // leaves his queue even though the column keeps his id for the audit trail
      const riderListAfter = await rpc('rider_orders', {}, riderToken);
      const onListAfter = Boolean(partId3) && JSON.stringify(riderListAfter.data || {}).includes(partId3);
      const heldNow = (await table('ledger_entries', `select=amount&account_type=eq.rider&account_id=eq.${riderId}`, adminToken)).data || [];
      const balanceNow = heldNow.reduce((n, r) => n + Number(r.amount), 0);
      console.log(`   refused cancel after assignment (rider had the food): part ${part3After?.status_code}, `
        + `rider_id on the part ${part3After?.rider_id ? 'STILL SET (' + String(part3After.rider_id).slice(0, 8) + ')' : 'cleared'}, `
        + `on the rider's list before ${onListBefore} / after ${onListAfter}, `
        + `ledger rows ${l3}, settlements ${s3}, rider balance ${balanceNow}`);
      // H1's guard, mirrored: without a part id "not on the list" is not evidence
      report('H4 the refused cancel leaves the bag on the rider\'s own queue and moves no money',
        Boolean(partId3) && onListAfter === true && balanceNow === 0,
        `part id ${partId3 ? 'found' : 'MISSING'}, `
          + `rider queue after the refusal ${onListAfter ? 'still holds the part' : 'NO LONGER HOLDS IT'}, `
          + `rider balance ${balanceNow}`);
    } else {
      report('H1 a third order is placed and the rider is assigned to it before the cancel', false, `place_order failed: ${errOf(place3)}`);
    }
  }
}
