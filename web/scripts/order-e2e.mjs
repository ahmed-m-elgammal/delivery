// order-e2e: the customer ordering path end to end on the Supabase TEST
// project, replaying exactly what the Flutter app does (same RPC names, same
// params, same column lists, publishable key only for the customer leg), then
// the vendor board, the status change back to the customer, and the admin view.
//
// Run in CI after tools/seed_order_e2e.sh. Every step prints PASS or FAIL and
// the exit code is 1 if anything failed. Secrets stay in the environment.
//
// Env:
//   SUPABASE_URL, SUPABASE_PUBLISHABLE_KEY, SUPABASE_PROJECT_REF   (repo secrets)
//   E2E_CUSTOMER_EMAIL / _PASSWORD, E2E_VENDOR_EMAIL / _PASSWORD,
//   E2E_ADMIN_EMAIL / _PASSWORD                                     (from the seed)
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
}

console.log(`\n${failures === 0 ? 'ALL PASS' : failures + ' FAILURE(S)'}`);
process.exit(failures ? 1 : 0);
