// Dashboards end-to-end cycle on the Supabase test project, using the
// dashboards' own code rather than a parallel implementation: the admin reads
// the vendor row and the settings the screens read, the vendor imports a menu
// through the import repository, the admin approves it through the approvals
// repository, a customer places a real order through place_order, the vendor
// board (vendor_board / vendor_order_action, migration 0050) shows the card, the
// vendor accepts it and marks it ready, and the admin reads the same part and
// its append-only status events.
//
// Every step prints PASS or FAIL and what was observed; the run exits 1 if any
// step fails. Steps that need a function which is not on main yet print PENDING
// and do not fail the run, so this file doubles as a readiness report and turns
// into a real assertion the moment that function exists.
//
// It only touches its own data: the vendor slug dash-cycle-kitchen, the logins
// from tools/seed_dash_cycle.sh and the orders of that customer.
// tools/cleanup_dash_cycle.sh removes those rows after the run.
import { readFileSync } from 'node:fs';
import { createClient, type SupabaseClient } from '@supabase/supabase-js';
import { parseDelimited } from '../src/features/menu-import/domain/csv.ts';
import { previewImport } from '../src/features/menu-import/domain/importRows.ts';
import { createSupabaseMenuImportRepository } from '../src/features/menu-import/data/menu-import-repository.ts';
import { createSupabaseMenuApprovalsRepository } from '../src/features/menu-approvals/data/menu-approvals-repository.ts';
import { withBusyRetry } from './dashboards-cycle-busy.mts';
import { runMoneyLegs } from './dashboards-cycle-money.mts';
import { runPromoLegs } from './dashboards-cycle-promos.mts';
import { runLiveLegs } from './dashboards-cycle-live.mts';
import { createSupabaseOrdersRepository, OrdersError } from '../src/features/orders/data/supabase-orders-repository.ts';

const need = (name: string): string => {
  const value = process.env[name];
  if (!value) throw new Error(`missing ${name}`);
  return value;
};
const url = need('SUPABASE_URL');
const key = need('SUPABASE_PUBLISHABLE_KEY');
const SLUG = 'dash-cycle-kitchen';
const SHEET = new URL('../tests/fixtures/menus/pizzacorner.csv', import.meta.url);
const NO_SUCH_BRANCH = '00000000-0000-4000-8000-0000000000ff';

let failures = 0;
let pending = 0;
function report(step: string, ok: boolean, observed: string) {
  if (!ok) {
    failures += 1;
    // A GitHub annotation can be read without a token and the run log cannot, so
    // a red nightly names the step that failed rather than only the job. An
    // annotation is one line, so any newline a message carries is flattened.
    console.log(`::error title=cycle step::${step} - ${observed}`.replace(/\r?\n/g, ' '));
  }
  console.log(`${ok ? 'PASS' : 'FAIL'} | ${step} | ${observed}`);
}
function later(step: string, why: string) {
  pending += 1;
  console.log(`PENDING | ${step} | ${why}`);
}
/** An observation that is neither a verdict nor a deferral: it must not touch
 * the pending count, which reads as "waiting on a later migration". */
function note(step: string, text: string) {
  console.log(`NOTE | ${step} | ${text}`);
}

const fresh = (): SupabaseClient =>
  createClient(url, key, { auth: { persistSession: false, autoRefreshToken: false } });
const errText = (e: { code?: string; message?: string } | null) =>
  e ? `${e.code ?? '?'} ${e.message ?? ''}`.trim() : 'none';
const isMissingFunction = (e: { code?: string; message?: string } | null) =>
  !!e && (e.code === 'PGRST202' || e.code === '42883' || /could not find the function|does not exist/i.test(e.message ?? ''));

async function signIn(email: string, password: string): Promise<SupabaseClient> {
  const client = fresh();
  const { error } = await client.auth.signInWithPassword({ email, password });
  if (error) throw new Error(`sign-in failed for a cycle login (${error.code ?? error.status})`);
  return client;
}

const preview = previewImport(parseDelimited(readFileSync(SHEET, 'utf8')));
const expectedItems = preview.products.length;
const expectedVariants = preview.products.reduce((n, p) => n + p.variants.length, 0);
const expectedTotal = preview.products.reduce(
  (n, p) => n + p.variants.reduce((m, v) => m + v.pricePiasters, 0),
  0,
);
console.log(`sheet: ${expectedItems} items, ${expectedVariants} size rows, ${preview.errorCount} problem rows`);

// 0. the cycle vendor is live for a customer, so the run has something to sell
const anon = fresh();
const vendorRow = await anon.from('vendors').select('id').eq('slug', SLUG).maybeSingle();
const vendorId = (vendorRow.data as { id: string } | null)?.id;
report('0 customer (publishable key only) sees the cycle vendor', !!vendorId, `id found: ${!!vendorId}, error: ${errText(vendorRow.error)}`);
if (!vendorId) {
  console.log('stopping: no cycle vendor, nothing else can be proven');
  process.exit(1);
}

// 1-3. what the admin screens read
const admin = await signIn(need('DASH_ADMIN_EMAIL'), need('DASH_ADMIN_PASSWORD'));
const adminVendor = await admin
  .from('vendors')
  .select('id, status, name, vendor_branches(id, name)')
  .eq('slug', SLUG)
  .maybeSingle();
const adminVendorRow = adminVendor.data as
  | { status: string; vendor_branches: { id: string; name: string }[] }
  | null;
const branches = adminVendorRow?.vendor_branches ?? [];
report(
  '1 admin reads the vendor with its branches (vendor list data path)',
  adminVendorRow?.status === 'active' && branches.length > 0,
  `status ${adminVendorRow?.status ?? 'none'}, branches ${branches.length}, error ${errText(adminVendor.error)}`,
);
const branchId = branches[0]?.id ?? '';
const settingsRow = await admin.from('settings').select('key, value').eq('key', 'cancel_window_min').maybeSingle();
report(
  '2 admin reads a business setting (settings screen data path)',
  (settingsRow.data as { value?: unknown } | null)?.value != null,
  `cancel_window_min present: ${!!settingsRow.data}, error ${errText(settingsRow.error)}`,
);

const approvals = createSupabaseMenuApprovalsRepository(admin);
const queueFor = async () =>
  (await approvals.listPending()).filter((edit) => edit.vendorName.en === 'Dash Cycle Kitchen');
const startQueue = await queueFor().catch(() => []);
report('3 the vendor has nothing pending at the start of the run', startQueue.length === 0, `pending ${startQueue.length}`);

// 4. the vendor imports the menu on their own session
const vendor = await signIn(need('DASH_VENDOR_EMAIL'), need('DASH_VENDOR_PASSWORD'));
const imported = await createSupabaseMenuImportRepository(vendor).submit(preview.products).then(
  (r) => ({ r, e: null as string | null }),
  (e: { code?: string; message?: string }) => ({ r: null, e: e.code ?? e.message ?? 'error' }),
);
report(
  '4 vendor import queues every item',
  imported.r?.sent === expectedItems,
  imported.r ? `sent ${imported.r.sent} of ${expectedItems}, left out ${imported.r.alreadyThere}` : `error ${imported.e}`,
);

// 5. the admin approves everything the vendor queued
const adminQueue = await queueFor().catch(() => []);
report('5a admin sees the vendor items in the queue', adminQueue.length === expectedItems, `queue ${adminQueue.length}, expected ${expectedItems}`);
let approved = 0;
let firstFailure = 'none';
for (const edit of adminQueue) {
  try {
    await approvals.approve({ id: edit.id, kind: edit.kind });
    approved += 1;
  } catch (e) {
    if (firstFailure === 'none') firstFailure = (e as { code?: string }).code ?? 'error';
  }
}
report('5b admin approves every item', approved === expectedItems, `approved ${approved}, first failure ${firstFailure}`);

// 6-7. the approved menu is live on both sides of the dashboard pair
const liveItems = async (client: SupabaseClient) =>
  client.from('items').select('id, item_variants(price)').eq('vendor_id', vendorId);
const asVendor = await liveItems(vendor);
const asCustomer = await liveItems(anon);
type ItemRow = { item_variants: { price: number }[] };
const priceSum = (rows: ItemRow[]) => rows.reduce((n, r) => n + r.item_variants.reduce((m, v) => m + Number(v.price), 0), 0);
const vendorItems = (asVendor.data ?? []) as unknown as ItemRow[];
const customerItems = (asCustomer.data ?? []) as unknown as ItemRow[];
report(
  '6 vendor reads the approved live menu with its prices',
  vendorItems.length === expectedItems && priceSum(vendorItems) === expectedTotal,
  `items ${vendorItems.length}/${expectedItems}, price sum ${priceSum(vendorItems)}/${expectedTotal}, error ${errText(asVendor.error)}`,
);
report(
  '7 customer reads the same live menu',
  customerItems.length === expectedItems,
  `items ${customerItems.length}/${expectedItems}, error ${errText(asCustomer.error)}`,
);

// 8. a real customer order through place_order, the production path
const customer = await signIn(need('DASH_CUSTOMER_EMAIL'), need('DASH_CUSTOMER_PASSWORD'));
const address = await customer.from('addresses').select('id').is('deleted_at', null).limit(1).maybeSingle();
const addressId = (address.data as { id: string } | null)?.id;
const variantIds = await customer
  .from('item_variants')
  .select('id, price, items!inner(vendor_id)')
  .eq('items.vendor_id', vendorId)
  .limit(2);
const lines = ((variantIds.data ?? []) as { id: string }[]).map((v) => ({ variant_id: v.id, quantity: 1 }));
const placed = lines.length === 2 && addressId
  ? await withBusyRetry('place_order', () =>
      customer.rpc('place_order', { p_address_id: addressId, p_lines: lines }),
    )
  : { data: null, error: { message: 'no address or no variants' } };
const orderId = placed.data as string | null;
report('8a customer places an order through place_order', !!orderId, `order ${!!orderId}, error ${errText(placed.error)}`);
if (!orderId) {
  console.log(`stopping: no order to follow (${failures} failed step(s) so far)`);
  process.exit(1);
}
const orderRead = await customer
  .from('orders')
  .select('items_total, delivery_fee_total, total_payable, derived_status, order_parts(id, status_code, items_total)')
  .eq('id', orderId)
  .maybeSingle();
const order = orderRead.data as
  | { items_total: number; delivery_fee_total: number; total_payable: number; derived_status: string; order_parts: { id: string; status_code: string; items_total: number }[] }
  | null;
const part = order?.order_parts?.[0];
report(
  '8b the server totals add up and the part starts placed',
  !!part && Number(order.total_payable) === Number(order.items_total) + Number(order.delivery_fee_total) && part.status_code === 'placed',
  `items ${order?.items_total}, fee ${order?.delivery_fee_total}, payable ${order?.total_payable}, part ${part?.status_code ?? 'none'}`,
);

// 9-10. the vendor board shows it, and the two actions move it
const board = createSupabaseOrdersRepository(vendor);
const cardOf = async () => {
  const snapshot = await board.loadBoard({ vendorId, branchId });
  return { snapshot, card: snapshot.orders.find((o) => o.totalPiasters === Number(part?.items_total)) };
};
const before = await cardOf().catch((e) => ({ snapshot: null, card: null, e: (e as OrdersError).code }));
const partId = before.card?.partId;
report(
  '9 vendor board shows the new order with its items and total',
  !!before.card && before.card.status === 'new' && before.card.itemCount === 2,
  before.card ? `card ${before.card.number}, status ${before.card.status}, items ${before.card.itemCount}` : `no card, error ${(before as { e?: string }).e ?? 'none'}`,
);
if (!partId) {
  console.log(`stopping: the vendor board never showed the order (${failures} failed step(s))`);
  process.exit(1);
}
const accepted = await board.accept(partId).then((o) => o.status, (e: OrdersError) => e.code);
report('10a vendor accepts the order', accepted === 'preparing', `status ${accepted}`);
const ready = await board.markReady(partId).then((o) => o.status, (e: OrdersError) => e.code);
report('10b vendor marks it ready', ready === 'ready', `status ${ready}`);

// 11. the admin reads the same part and the append-only events behind it
const adminPart = await admin.from('order_parts').select('id, status_code').eq('id', partId).maybeSingle();
const events = await admin
  .from('order_events')
  .select('status_code, actor_role, at')
  .eq('order_id', orderId)
  .order('at', { ascending: true });
const statuses = ((events.data ?? []) as { status_code: string }[]).map((e) => e.status_code);
const expectedEvents = ['placed', 'accepted', 'preparing', 'ready'];
report(
  '11a admin reads the part the vendor moved',
  (adminPart.data as { status_code?: string } | null)?.status_code === 'ready',
  `part ${(adminPart.data as { status_code?: string } | null)?.status_code ?? 'none'}, error ${errText(adminPart.error)}`,
);
report(
  '11b every status change is one append-only event, in order',
  JSON.stringify(statuses) === JSON.stringify(expectedEvents),
  `events ${statuses.join(',') || 'none'}, error ${errText(events.error)}`,
);

// 12. a vendor cannot read or move another branch's board
const foreign = await board.loadBoard({ vendorId, branchId: NO_SUCH_BRANCH }).then(
  () => 'loaded (BAD)',
  (e: OrdersError) => e.code,
);
report('12 a vendor board on a branch that is not theirs is refused', foreign === 'not_your_order', `result ${foreign}`);

// 13. admin creates a vendor, cannot activate it before a login is linked,
// links the owner and activates it (admin_create_vendor, 0055)
const newSlug = `dash-cycle-new-${Date.now()}`;
const created = await admin.rpc('admin_create_vendor', {
  p_type_code: 'restaurant',
  p_slug: newSlug,
  p_name: { ar: 'مطعم دورة', en: 'Cycle New Vendor' },
  p_delivery_mode: 'platform_riders',
  p_branch_name: 'Main',
});
if (created.error && isMissingFunction(created.error)) {
  later('13 admin creates and approves a vendor', 'admin_create_vendor is not on main yet (0055)');
} else {
  const newVendorId = created.data as string | null;
  const hidden = await anon.from('vendors').select('id').eq('slug', newSlug).maybeSingle();
  // a vendor goes live only with a login that can run it and an open branch
  // (0055), so the first activation is refused; it works once the owner is linked
  const early = newVendorId
    ? await admin.rpc('admin_set_vendor_status', { p_vendor_id: newVendorId, p_status: 'active' })
    : { error: created.error };
  const refused = /needs_staff_and_branch/.test(early.error?.message ?? '');
  const owner = await admin.from('users').select('id').eq('email', need('DASH_VENDOR_EMAIL')).maybeSingle();
  const ownerId = (owner.data as { id?: string } | null)?.id ?? '';
  const linked = newVendorId && ownerId
    ? await admin.rpc('admin_assign_vendor_staff', { p_vendor_id: newVendorId, p_user_id: ownerId })
    : { error: { message: 'no owner id' } };
  const activated = newVendorId
    ? await admin.rpc('admin_set_vendor_status', { p_vendor_id: newVendorId, p_status: 'active' })
    : { error: created.error };
  const visible = await anon.from('vendors').select('id').eq('slug', newSlug).maybeSingle();
  report(
    '13 admin creates a draft vendor, a customer cannot see it, activation without a login is refused, admin links the owner, activates it, a customer can',
    !!newVendorId && !hidden.data && refused && !linked.error && !activated.error && !!visible.data,
    `created ${!!newVendorId}, hidden while draft ${!hidden.data}, refused without a login ${refused}, owner linked ${!linked.error}, activated ${!activated.error}, visible ${!!visible.data}`,
  );
}

// 20-32. promos: the admin creates a code, the customer applies it at
// checkout, the vendor and the admin see the discount (0044, 0067, 0028)
await runPromoLegs({
  admin,
  vendor,
  customer,
  vendorId,
  branchId,
  report,
  later,
});

// 33-36. the live half: the vendor board and the customer's tracking screen
// get their Realtime events, and a status change writes the notification row
await runLiveLegs({ admin, vendor, customer, vendorId, branchId, report, later, note });

// 14-19. riders, delivery and cash settlement (0059, 0060)
await runMoneyLegs({
  admin,
  vendor,
  customer,
  vendorId,
  orderId,
  partId,
  riderEmail: need('DASH_CUSTOMER_EMAIL'),
  report,
  later,
});

const summary = failures === 0 ? `CYCLE COMPLETE: every step passed${pending ? ` (${pending} pending on later migrations)` : ''}` : `CYCLE FAILED: ${failures} step(s) did not pass`;
console.log(summary);
process.exit(failures === 0 ? 0 : 1);
