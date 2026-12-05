// order-e2e: the customer ordering path end to end on the Supabase TEST
// project, replaying exactly what the Flutter app does (same RPC names, same
// params, same column lists, publishable key only for the customer leg), then
// the vendor board, the status change back to the customer, the admin view, the
// rider's pickup / on-the-way / delivered walk with the money rows it writes,
// and an admin cancel after a rider is assigned.
//
// Run in CI after tools/seed_order_e2e.sh. Every step prints PASS or FAIL and
// the exit code is 1 if anything failed. Secrets stay in the environment.
//
// Env:
//   SUPABASE_URL, SUPABASE_PUBLISHABLE_KEY, SUPABASE_PROJECT_REF   (repo secrets)
//   E2E_CUSTOMER_EMAIL / _PASSWORD, E2E_VENDOR_EMAIL / _PASSWORD,
//   E2E_ADMIN_EMAIL / _PASSWORD, E2E_RIDER_EMAIL / _PASSWORD        (from the seed)
//   E2E_VENDOR_SLUG   default demo-marketak-kitchen
//   E2E_PROMO_CODE    default E2E10
//   CYCLE_TEST_OK=yes (refuses to run without it, like the other cycle scripts)

const need = (name) => {
  const v = process.env[name];
  if (!v) throw new Error(`missing ${name}`);
  return v;
};
const URL = need('SUPABASE_URL').replace(/\/$/, '');
const KEY = need('SUPABASE_PUBLISHABLE_KEY');
const REF = need('SUPABASE_PROJECT_REF');
const SLUG = process.env.E2E_VENDOR_SLUG || 'demo-marketak-kitchen';
const PROMO = process.env.E2E_PROMO_CODE || 'E2E10';

// guards: this script writes orders, so it must be the test project, out loud
const host = URL.replace(/^https?:\/\//, '').split('/')[0];
if (process.env.CYCLE_TEST_OK !== 'yes') throw new Error('refusing: set CYCLE_TEST_OK=yes for the test project only');
if (/prod/i.test(host)) throw new Error('refusing: the URL looks like production');
if (host !== `${REF}.supabase.co` && host !== `${REF}.supabase.in`) throw new Error('refusing: the URL host does not belong to SUPABASE_PROJECT_REF');

let failures = 0;
function report(step, ok, observed) {
  if (!ok) failures++;
  console.log(`${ok ? 'PASS' : 'FAIL'} | ${step} | ${observed}`);
}
const errOf = (r) => (r.data && (r.data.message || r.data.error_description || r.data.msg)) || JSON.stringify(r.data).slice(0, 240);

async function req(path, { method = 'GET', body, token, prefer } = {}) {
  const res = await fetch(`${URL}${path}`, {
    method,
    headers: {
      apikey: KEY,
      Authorization: `Bearer ${token || KEY}`,
      'Content-Type': 'application/json',
      ...(prefer ? { Prefer: prefer } : {}),
    },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  const text = await res.text();
  let data; try { data = text ? JSON.parse(text) : null; } catch { data = text; }
  return { status: res.status, data };
}
const rpc = (name, params, token) => req(`/rest/v1/rpc/${name}`, { method: 'POST', body: params ?? {}, token });
const table = (name, query, token) => req(`/rest/v1/${name}?${query}`, { token });

async function signIn(email, password) {
  const r = await req('/auth/v1/token?grant_type=password', { method: 'POST', body: { email, password } });
  const token = r.data?.access_token;
  if (!token) throw new Error(`sign-in failed for ${email}: ${r.status} ${errOf(r)}`);
  return token;
}

const ORDER_COLS = 'id,derived_status,placed_at,items_total,delivery_fee_total,total_payable,payment_method,cancelled_at,'
  + 'order_parts(id,vendor_id,branch_id,flow_code,status_code,items_total,prep_time_min,accepted_at,cancellable_until,vendors(name),'
  + 'order_items(variant_id,quantity,unit_price,line_total))';

// ============================================================ A. guest leg
const SETTINGS = ['service_area_city', 'multi_vendor_cart_enabled', 'max_vendors_per_cart', 'cancel_window_min', 'help_whatsapp_number'];
const st = await table('settings', `select=key,value&key=in.(${SETTINGS.map((k) => `"${k}"`).join(',')})`);
const settings = {};
if (Array.isArray(st.data)) for (const r of st.data) settings[r.key] = r.value;
report('A1 a guest reads the public settings the app uses', st.status === 200 && Object.keys(settings).length >= 4,
  `http ${st.status}, ${Object.keys(settings).join(',') || 'none'}`);

// the vendor this run needs, by slug: the seed's own row first, then its card
// in the guest list. Another cycle's vendor may be anywhere in that list, so
// nothing here depends on what else the test project holds.
const seeded = await table('vendors', `select=id,slug,status&slug=eq.${SLUG}`);
const seededRow = Array.isArray(seeded.data) ? seeded.data[0] : null;
const cards = await rpc('catalog_vendor_cards', { p_vendor_id: null });
const vendors = Array.isArray(cards.data) ? cards.data : [];
const vendor = seededRow ? vendors.find((v) => v.vendor_id === seededRow.id) : null;
report('A2 the vendor the e2e needs is on the menu list, by slug', !!vendor && seededRow.status === 'active',
  `slug ${SLUG}: ${seededRow ? seededRow.status : 'not found'}, http ${cards.status}, ${vendors.length} vendors: ${vendors.map((v) => `${v.name?.en}(open=${v.is_open},fee=${v.from_fee})`).join('; ')}`);
if (!vendor) { console.log('\ncannot continue without a vendor'); process.exit(1); }
report('A3 the seeded vendor is open now (fixture: 24h branch hours)', vendor.is_open === true,
  `is_open=${vendor.is_open}, next_open_local=${vendor.next_open_local ?? 'now'}`);

const cats = await table('categories', `select=id,name&vendor_id=eq.${vendor.vendor_id}&is_active=eq.true&order=sort_order`);
const items = await table('items', `select=id,name,is_available,sold_by_weight,sort_order,item_variants(id,label,price,is_available,sort_order)&vendor_id=eq.${vendor.vendor_id}&order=sort_order`);
const variants = [];
for (const it of items.data || []) for (const v of it.item_variants || []) {
  if (v.is_available && it.is_available && !it.sold_by_weight) variants.push({ itemId: it.id, itemName: it.name?.en, variantId: v.id, price: v.price });
}
report('A4 the menu reads: categories, items and purchasable variants', (cats.data?.length || 0) > 0 && variants.length >= 2,
  `categories ${cats.data?.length ?? 0}, items ${items.data?.length ?? 0}, purchasable variants ${variants.length}: ${variants.map((v) => `${v.itemName}=${v.price}`).join(', ')}`);

const found = await rpc('search_dishes', { p_query: variants[0]?.itemName?.split(' ')[0] || 'chicken', p_limit: 10 });
const hit = (found.data || []).find((r) => r.vendor_id === vendor.vendor_id);
report('A5 search_dishes finds the vendor\'s dish and returns an orderable variant_id', found.status === 200 && !!hit && !!hit.variant_id,
  `http ${found.status}, ${found.data?.length ?? 0} hits` + (hit ? `, first ${hit.item_name?.en} ${hit.price}` : ', none from the seeded vendor'));

const guestPlace = await rpc('place_order', { p_address_id: null, p_lines: [{ variant_id: variants[0].variantId, quantity: 1 }], p_promo_code: null, p_fulfilment: 'delivery' });
report('A6 a guest cannot place an order', guestPlace.status >= 400, `http ${guestPlace.status} ${errOf(guestPlace)}`);

// ============================================================ B. customer leg
const customer = await signIn(need('E2E_CUSTOMER_EMAIL'), need('E2E_CUSTOMER_PASSWORD'));
report('B1 the seeded customer signs in', !!customer, 'session opened');

const profile = await rpc('profile_status', {}, customer);
report('B2 the profile gate passes (name and phone stored)', profile.status === 200 && profile.data?.complete === true,
  `http ${profile.status}, ${JSON.stringify(profile.data)}`);

const addrs = await table('addresses', 'select=id,line,phone,is_default&deleted_at=is.null&order=is_default.desc,created_at', customer);
const address = Array.isArray(addrs.data) ? addrs.data[0] : null;
report('B3 checkout finds a default address', addrs.status === 200 && !!address,
  `http ${addrs.status}, ${JSON.stringify(addrs.data)}`);

// the cart as the app builds it: one line per variant. The delivery fee the
// cart shows is the one quote_cart answers (0079, #294); the card's from_fee is
// only the fallback the app uses while that quote is loading, so it is used
// here only when the quote itself failed.
const lines = variants.slice(0, 2).map((v) => ({ variant_id: v.variantId, quantity: 1 }));
const itemsTotal = variants.slice(0, 2).reduce((n, v) => n + v.price, 0);

const quote = await rpc('quote_cart', { p_address_id: null, p_lines: lines, p_fulfilment: 'delivery' }, customer);
const quoteFee = Number(quote.data?.delivery_fee);
report('B4 the cart quotes the fee before ordering (quote_cart)', quote.status === 200 && Number.isFinite(quoteFee),
  `http ${quote.status}, ${quote.status === 200 ? JSON.stringify(quote.data) : errOf(quote)}`);
report('B4b the quote prices the same items the menu shows', Number(quote.data?.items_total) === itemsTotal,
  `menu ${itemsTotal}, quote ${quote.data?.items_total}`);
const shownFee = Number.isFinite(quoteFee) ? quoteFee : vendor.from_fee;

const priced = await rpc('price_cart_promo', {
  p_code: PROMO,
  p_items: [{ vendor_id: vendor.vendor_id, line_total: itemsTotal }],
  p_delivery_fee: shownFee,
  p_vendor_discount: 0,
}, customer);
report('B4c the promo prices at checkout (price_cart_promo)', priced.status === 200 && priced.data?.valid === true,
  `http ${priced.status}, ${JSON.stringify(priced.data)}`);
const discount = priced.data?.valid === true ? Number(priced.data.discount_total || 0) : 0;
const expectedTotal = itemsTotal + shownFee - discount;
console.log(`   cart: items ${itemsTotal} + delivery ${shownFee} - discount ${discount} = ${expectedTotal}`);

const place = await rpc('place_order', { p_address_id: address?.id ?? null, p_lines: lines, p_promo_code: PROMO, p_fulfilment: 'delivery' }, customer);
const orderId = typeof place.data === 'string' ? place.data : null;
report('B5 place_order (cash, delivery, promo) creates the order', place.status === 200 && !!orderId,
  `http ${place.status}, ${orderId ? 'order ' + orderId : 'error: ' + errOf(place)}`);

let order = null;
if (orderId) {
  const read = await table('orders', `select=${ORDER_COLS}&id=eq.${orderId}`, customer);
  order = Array.isArray(read.data) ? read.data[0] : null;
  report('B6 the customer reads the order back with the app\'s own column list', read.status === 200 && !!order,
    `http ${read.status}, ${order ? 'read' : 'error: ' + errOf(read)}`);
  const part = order?.order_parts?.[0];
  const partItems = (part?.order_items || []).reduce((n, l) => n + Number(l.line_total || 0), 0);
  const unitPricesOk = (part?.order_items || []).every((l) => variants.some((v) => v.variantId === l.variant_id && v.price === Number(l.unit_price)));
  report('B7 every line keeps its variant_id and the menu unit price', (part?.order_items || []).length === lines.length && unitPricesOk,
    `${(part?.order_items || []).length}/${lines.length} lines, unit prices ${unitPricesOk ? 'match the menu' : 'DIFFER: ' + JSON.stringify(part?.order_items)}`);
  report('B8 the charged items total is the menu price the app showed', Number(order?.items_total) === itemsTotal,
    `menu ${itemsTotal}, charged ${order?.items_total}`);
  report('B9 the charged delivery fee equals the fee quote_cart showed the cart', Number(order?.delivery_fee_total) === shownFee,
    `quote showed ${shownFee}, charged ${order?.delivery_fee_total}` + (Number(order?.delivery_fee_total) !== shownFee ? '  <-- the customer saw a different total' : ''));
  report('B10 THE TOTAL THE CART SHOWED IS THE TOTAL THE SERVER CHARGED (promo applied)',
    Number(order?.total_payable) === expectedTotal,
    `cart ${expectedTotal}, charged ${order?.total_payable}` + (Number(order?.total_payable) !== expectedTotal ? '  <-- mismatch' : ''));
  report('B11 the order is internally consistent: items + delivery - discount = total',
    Number(order?.items_total) + Number(order?.delivery_fee_total) - discount === Number(order?.total_payable),
    `${order?.items_total} + ${order?.delivery_fee_total} - ${discount} vs ${order?.total_payable}`);
  report('B12 cash on delivery is recorded', order?.payment_method === 'cash', `payment_method ${order?.payment_method}`);
  report('B13 the order starts at placed with one part for the vendor', order?.derived_status === 'placed' && part?.status_code === 'placed' && part?.vendor_id === vendor.vendor_id,
    `derived ${order?.derived_status}, part ${part?.status_code}, vendor ${part?.vendor_id === vendor.vendor_id}`);

  const events = await table('order_events', `select=status_code,part_id,at&order_id=eq.${orderId}&order=at`, customer);
  report('B14 the tracking timeline reads the placed event', events.status === 200 && (events.data || []).some((e) => e.status_code === 'placed'),
    `http ${events.status}, ${(events.data || []).map((e) => e.status_code).join(',') || 'none'}`);
  const steps = await table('status_steps', 'select=flow_code,code,position,text_key,kind,is_terminal&order=position', customer);
  const flowSteps = (steps.data || []).filter((s) => s.flow_code === part?.flow_code);
  report('B15 the status steps come from the config table for this flow', steps.status === 200 && flowSteps.length > 0,
    `http ${steps.status}, flow ${part?.flow_code}: ${flowSteps.map((s) => s.code).join(' > ')}`);
  const list = await table('orders', 'select=id,derived_status&order=placed_at.desc&limit=20', customer);
  report('B16 the orders list shows the new order as active', list.status === 200 && (list.data || []).some((o) => o.id === orderId),
    `http ${list.status}, ${list.data?.length ?? 0} orders, newest ${list.data?.[0]?.derived_status}`);

  // ======================================================== C. vendor leg
  const vendorToken = await signIn(need('E2E_VENDOR_EMAIL'), need('E2E_VENDOR_PASSWORD'));
  const branches = await table('vendor_branches', `select=id,name,is_active&vendor_id=eq.${vendor.vendor_id}&is_active=eq.true`, vendorToken);
  const branchId = (branches.data || [])[0]?.id;
  report('C1 the vendor signs in and reads their branch', !!branchId, `http ${branches.status}, ${JSON.stringify(branches.data)}`);
  if (branchId) {
    const board = await rpc('vendor_board', { p_branch_id: branchId }, vendorToken);
    const boardText = JSON.stringify(board.data || {});
    report('C2 THE VENDOR BOARD SHOWS THE NEW ORDER', board.status === 200 && boardText.includes(part.id),
      `http ${board.status}, ${boardText.includes(part.id) ? 'part on the board' : 'part missing'}`);
    const card = await rpc('vendor_board_card', { p_part_id: part.id }, vendorToken);
    report('C3 the vendor opens the order card', card.status === 200 && !!card.data, `http ${card.status}, ${card.data ? 'card read' : 'null'}`);

    const accept = await rpc('vendor_order_action', { p_part_id: part.id, p_action: 'accept', p_prep_min: 15 }, vendorToken);
    const afterAccept = await table('orders', `select=derived_status,order_parts(status_code,prep_time_min)&id=eq.${orderId}`, customer);
    const aRow = Array.isArray(afterAccept.data) ? afterAccept.data[0] : null;
    report('C4 the vendor accepts, and the customer sees accepted/preparing',
      accept.status === 200 && ['accepted', 'preparing'].includes(aRow?.order_parts?.[0]?.status_code),
      `accept http ${accept.status}${accept.status !== 200 ? ' ' + errOf(accept) : ''}, customer sees ${aRow?.order_parts?.[0]?.status_code} / order ${aRow?.derived_status}`);

    const ready = await rpc('vendor_order_action', { p_part_id: part.id, p_action: 'ready' }, vendorToken);
    const afterReady = await table('orders', `select=derived_status,order_parts(status_code)&id=eq.${orderId}`, customer);
    const rRow = Array.isArray(afterReady.data) ? afterReady.data[0] : null;
    report('C5 the vendor marks it ready and the status flows back to the customer',
      ready.status === 200 && rRow?.order_parts?.[0]?.status_code === 'ready',
      `ready http ${ready.status}${ready.status !== 200 ? ' ' + errOf(ready) : ''}, customer sees ${rRow?.order_parts?.[0]?.status_code} / order ${rRow?.derived_status}`);
    const events2 = await table('order_events', `select=status_code,actor_role&order_id=eq.${orderId}&order=at`, customer);
    const byVendor = (events2.data || []).filter((e) => e.actor_role === 'vendor_staff').map((e) => e.status_code);
    report('C6 the timeline shows the vendor\'s own steps, in order', byVendor.join(',') === 'accepted,preparing,ready',
      `vendor events: ${byVendor.join(',') || 'none'}`);
  }

  // ======================================================== D. admin leg
  const adminToken = await signIn(need('E2E_ADMIN_EMAIL'), need('E2E_ADMIN_PASSWORD'));
  const adminRow = await rpc('admin_order_row', { p_order_id: orderId }, adminToken);
  report('D1 THE ADMIN DASHBOARD SEES THE SAME ORDER', adminRow.status === 200 && !!adminRow.data,
    `http ${adminRow.status}, ${adminRow.status === 200 ? 'row read' : errOf(adminRow)}`);
  const adminPage = await rpc('admin_orders_page', { p_status: null, p_cursor: null, p_size: 20 }, adminToken);
  report('D2 the admin orders list includes it', adminPage.status === 200 && JSON.stringify(adminPage.data || {}).includes(orderId),
    `http ${adminPage.status}${adminPage.status !== 200 ? ' ' + errOf(adminPage) : ''}`);

  // ======================================================== E. cancel leg
  const place2 = await rpc('place_order', { p_address_id: address?.id ?? null, p_lines: [{ variant_id: variants[0].variantId, quantity: 1 }], p_promo_code: null, p_fulfilment: 'delivery' }, customer);
  const order2 = typeof place2.data === 'string' ? place2.data : null;
  if (order2) {
    const cancel = await rpc('cancel_order', { p_order_id: order2, p_reason: null }, customer);
    const read2 = await table('orders', `select=derived_status,cancelled_at&id=eq.${order2}`, customer);
    const row2 = Array.isArray(read2.data) ? read2.data[0] : null;
    // cancel_order returns void (0036), so PostgREST answers 204 No Content: the
    // call succeeded on any 2xx, and the row is what proves the cancel landed
    const cancelOk = cancel.status >= 200 && cancel.status < 300;
    report('E1 the customer cancels inside the window and the order reads cancelled',
      cancelOk && (row2?.derived_status === 'cancelled' || !!row2?.cancelled_at),
      `cancel http ${cancel.status}${cancelOk ? '' : ' ' + errOf(cancel)}, now ${JSON.stringify(row2)}`);
  } else {
    report('E1 the customer cancels inside the window and the order reads cancelled', false, `second place_order failed: ${errOf(place2)}`);
  }

  // ======================================================== F. pickup leg
  const pick = await rpc('place_order', { p_address_id: null, p_lines: [{ variant_id: variants[0].variantId, quantity: 1 }], p_promo_code: null, p_fulfilment: 'pickup' }, customer);
  const pickId = typeof pick.data === 'string' ? pick.data : null;
  let pickRow = null;
  if (pickId) {
    const r = await table('orders', `select=id,derived_status,delivery_fee_total,total_payable,order_parts(flow_code,status_code)&id=eq.${pickId}`, customer);
    pickRow = Array.isArray(r.data) ? r.data[0] : null;
  }
  report('F1 a pickup order carries no delivery fee and runs the pickup flow',
    !!pickRow && Number(pickRow.delivery_fee_total) === 0 && pickRow.order_parts?.[0]?.flow_code === 'pickup',
    pickRow ? JSON.stringify(pickRow) : `refused: ${errOf(pick)}`);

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
    const commission = Math.round((fee * pct) / 100);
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
      + `commission = round(${fee} x ${pct}%) = ${commission}`);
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
    const place3 = await rpc('place_order', { p_address_id: address?.id ?? null, p_lines: [{ variant_id: variants[0].variantId, quantity: 1 }], p_promo_code: null, p_fulfilment: 'delivery' }, customer);
    const order3 = typeof place3.data === 'string' ? place3.data : null;
    if (order3) {
      const p3 = await table('order_parts', `select=id,status_code,rider_id,fulfilment,delivery_mode&order_id=eq.${order3}`, adminToken);
      const part3 = Array.isArray(p3.data) ? p3.data[0] : null;
      // the vendor readies it first, so the rider is picking up food that exists
      const v3 = await signIn(need('E2E_VENDOR_EMAIL'), need('E2E_VENDOR_PASSWORD'));
      await rpc('vendor_order_action', { p_part_id: part3?.id, p_action: 'accept', p_prep_min: 10 }, v3);
      await rpc('vendor_order_action', { p_part_id: part3?.id, p_action: 'ready' }, v3);
      const a3 = await rpc('admin_assign_rider', { p_order_id: order3, p_rider_id: riderId }, adminToken);
      // the worst case for the question: the rider has the food in hand
      const pickup3 = await rpc('rider_order_action', { p_part_id: part3?.id, p_action: 'picked_up' }, riderToken);
      const riderListBefore = await rpc('rider_orders', {}, riderToken);
      const onListBefore = JSON.stringify(riderListBefore.data || {}).includes(part3?.id || '');
      const ledgerBefore = await table('ledger_entries', `select=id&order_id=eq.${order3}`, adminToken);
      const settleBefore2 = await table('settlements', `select=id&account_id=eq.${riderId}`, adminToken);
      report('H1 a third order is readied, assigned to the rider, and picked up before the cancel',
        a3.status === 200 && pickup3.status >= 200 && pickup3.status < 300 && onListBefore,
        `assign http ${a3.status}${a3.status !== 200 ? ' ' + errOf(a3) : ''}, `
          + `pickup http ${pickup3.status}${pickup3.status >= 300 ? ' ' + errOf(pickup3) : ''}, `
          + `on the rider's own list: ${onListBefore}`);

      const cancel3 = await rpc('admin_cancel_order', { p_order_id: order3, p_reason: 'e2e: cancel after rider assignment' }, adminToken);
      const after3 = await table('orders', `select=derived_status,cancelled_at,cancel_reason,order_parts(id,status_code,rider_id)&id=eq.${order3}`, adminToken);
      const row3 = Array.isArray(after3.data) ? after3.data[0] : null;
      const part3After = row3?.order_parts?.[0];
      report('H2 the admin cancel lands: the order and the part read cancelled with the reason',
        cancel3.status === 200 && row3?.derived_status === 'cancelled' && part3After?.status_code === 'cancelled'
          && row3?.cancel_reason === 'e2e: cancel after rider assignment',
        `cancel http ${cancel3.status}${cancel3.status !== 200 ? ' ' + errOf(cancel3) : ''}, `
          + `order ${row3?.derived_status}, part ${part3After?.status_code}, reason ${JSON.stringify(row3?.cancel_reason)}`);

      const ledgerAfter3 = await table('ledger_entries', `select=id,entry_type,amount&order_id=eq.${order3}`, adminToken);
      const settleAfter3 = await table('settlements', `select=id,amount&account_id=eq.${riderId}`, adminToken);
      const l3 = (ledgerAfter3.data || []).length;
      const s3 = (settleAfter3.data || []).length;
      report('H3 the cancel writes no ledger row and no settlement row for that order',
        l3 === (ledgerBefore.data || []).length && s3 === (settleBefore2.data || []).length,
        `ledger rows for the order ${l3} (was ${(ledgerBefore.data || []).length}), `
          + `settlements for the rider ${s3} (was ${(settleBefore2.data || []).length})`);

      // the rider's own list is what "released" means for him: rider_orders()
      // drops every part whose step is terminal (0084), so a cancelled part
      // leaves his queue even though the column keeps his id for the audit trail
      const riderListAfter = await rpc('rider_orders', {}, riderToken);
      const onListAfter = JSON.stringify(riderListAfter.data || {}).includes(part3?.id || '');
      const heldNow = (await table('ledger_entries', `select=amount&account_type=eq.rider&account_id=eq.${riderId}`, adminToken)).data || [];
      const balanceNow = heldNow.reduce((n, r) => n + Number(r.amount), 0);
      console.log(`   cancel-after-assignment (rider had the food): part ${part3After?.status_code}, `
        + `rider_id on the part ${part3After?.rider_id ? 'STILL SET (' + String(part3After.rider_id).slice(0, 8) + ')' : 'cleared'}, `
        + `on the rider's list before ${onListBefore} / after ${onListAfter}, `
        + `ledger rows ${l3}, settlements ${s3}, rider balance ${balanceNow}`);
      report('H4 the cancelled order leaves the rider\'s own queue and moves no money',
        onListAfter === false && balanceNow === 0,
        `rider queue after the cancel ${onListAfter ? 'STILL HOLDS THE PART' : 'no longer holds it'}, rider balance ${balanceNow}`);
    } else {
      report('H1 a third order is placed and the rider is assigned to it before the cancel', false, `place_order failed: ${errOf(place3)}`);
    }
  }
}

console.log(`\n${failures === 0 ? 'ALL PASS' : failures + ' FAILURE(S)'}`);
process.exit(failures ? 1 : 0);
