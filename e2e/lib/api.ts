// The API layer of this suite.
//
// Every call here is plain HTTP against the Supabase TEST project, using the
// same RPCs and table reads the Flutter app makes, with the publishable key and
// a real signed-in user's token. Nothing in this file touches a screen.
//
// The customer app and the rider app have no browser build, so their legs of
// the order live here and every spec that uses them says "API" in the step
// name. This file is not app coverage and must never be reported as such.

export interface HttpResult {
  status: number;
  // Row shapes differ per call; the specs narrow what they need.
  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  data: any;
}

export const need = (name: string): string => {
  const value = process.env[name];
  if (!value) throw new Error(`missing ${name}`);
  return value;
};

const baseUrl = (process.env.SUPABASE_URL ?? '').replace(/\/$/, '');
const publishableKey = process.env.SUPABASE_PUBLISHABLE_KEY ?? '';
const projectRef = process.env.SUPABASE_PROJECT_REF ?? '';

/**
 * The same guard the repo's other end-to-end walks use: this suite writes
 * orders, so it refuses to run anywhere but the test project.
 */
export function assertTestProject(): void {
  const host = baseUrl.replace(/^https?:\/\//, '').split('/')[0] ?? '';
  if (process.env.CYCLE_TEST_OK !== 'yes') throw new Error('refusing: set CYCLE_TEST_OK=yes for the test project only');
  if (/prod/i.test(host)) throw new Error('refusing: the URL looks like production');
  if (!projectRef || (host !== `${projectRef}.supabase.co` && host !== `${projectRef}.supabase.in`)) {
    throw new Error('refusing: the URL host does not belong to SUPABASE_PROJECT_REF');
  }
}

export const errorText = (result: HttpResult): string => {
  const body = result.data;
  if (body && typeof body === 'object') {
    const message = body.message ?? body.error_description ?? body.msg ?? body.hint;
    if (typeof message === 'string') return message;
  }
  return JSON.stringify(body).slice(0, 240);
};

async function req(
  path: string,
  options: { method?: string; body?: unknown; token?: string } = {},
): Promise<HttpResult> {
  const response = await fetch(`${baseUrl}${path}`, {
    method: options.method ?? 'GET',
    headers: {
      apikey: publishableKey,
      Authorization: `Bearer ${options.token ?? publishableKey}`,
      'Content-Type': 'application/json',
    },
    body: options.body === undefined ? undefined : JSON.stringify(options.body),
  });
  const text = await response.text();
  let data: unknown = null;
  try {
    data = text ? JSON.parse(text) : null;
  } catch {
    data = text;
  }
  return { status: response.status, data };
}

export const rpc = (name: string, params: unknown, token?: string): Promise<HttpResult> =>
  req(`/rest/v1/rpc/${name}`, { method: 'POST', body: params ?? {}, token });

export const table = (name: string, query: string, token?: string): Promise<HttpResult> =>
  req(`/rest/v1/${name}?${query}`, { token });

/** A real sign-in on the auth server: the same call the app and the dashboards make. */
export async function signIn(email: string, password: string): Promise<string> {
  const result = await req('/auth/v1/token?grant_type=password', {
    method: 'POST',
    body: { email, password },
  });
  const token = result.data?.access_token;
  if (typeof token !== 'string') throw new Error(`sign-in failed for ${email}: ${result.status} ${errorText(result)}`);
  return token;
}

export async function userIdOf(token: string): Promise<string> {
  const me = await req('/auth/v1/user', { token });
  const id = me.data?.id;
  if (typeof id !== 'string') throw new Error(`could not read the signed-in user: ${me.status} ${errorText(me)}`);
  return id;
}

export interface VendorFixture {
  id: string;
  nameEn: string;
  variantId: string;
}

/** The seeded vendor, the first thing on its menu a customer can actually buy. */
export async function vendorFixture(slug: string): Promise<VendorFixture> {
  const vendor = await table('vendors', `select=id,slug,name&slug=eq.${slug}`);
  const row = Array.isArray(vendor.data) ? vendor.data[0] : null;
  if (!row) throw new Error(`no vendor with slug ${slug}`);
  const items = await table(
    'items',
    `select=id,is_available,sold_by_weight,sort_order,item_variants(id,label,price,is_available,sort_order)`
      + `&vendor_id=eq.${row.id}&order=sort_order`,
  );
  const menu = Array.isArray(items.data) ? items.data : [];
  for (const item of menu) {
    if (item.is_available === false || item.sold_by_weight === true) continue;
    const variant = (item.item_variants ?? []).find((candidate: { is_available?: boolean }) => candidate.is_available !== false);
    if (variant) return { id: row.id, nameEn: row.name?.en ?? '', variantId: variant.id };
  }
  throw new Error(`the menu of ${slug} has nothing a customer can buy`);
}

export async function defaultAddressId(customerToken: string): Promise<string | null> {
  const result = await table(
    'addresses',
    'select=id,line,is_default&deleted_at=is.null&order=is_default.desc,created_at&limit=1',
    customerToken,
  );
  const row = Array.isArray(result.data) ? result.data[0] : null;
  return row?.id ?? null;
}

/** place_order, exactly as the customer app calls it (cash, delivery, no promo). */
export async function placeOrder(
  customerToken: string,
  addressId: string | null,
  variantId: string,
  quantity = 1,
): Promise<string> {
  const result = await rpc(
    'place_order',
    {
      p_address_id: addressId,
      p_lines: [{ variant_id: variantId, quantity }],
      p_promo_code: null,
      p_fulfilment: 'delivery',
    },
    customerToken,
  );
  const orderId = typeof result.data === 'string' ? result.data : null;
  if (!orderId) throw new Error(`place_order failed: ${result.status} ${errorText(result)}`);
  return orderId;
}

export interface PartRow {
  id: string;
  status_code: string;
  fulfilment: string;
  delivery_mode: string;
  items_total: number;
  vendor_discount: number;
  promo_discount: number;
  commission_pct: number | null;
  cancellable_until: string | null;
  rider_id: string | null;
}

export interface OrderRow {
  id: string;
  derived_status: string;
  placed_at: string;
  items_total: number;
  delivery_fee_total: number;
  total_payable: number;
  payment_method: string;
  order_parts: PartRow[];
}

const ORDER_COLUMNS =
  'id,derived_status,placed_at,items_total,delivery_fee_total,total_payable,payment_method,'
  + 'order_parts(id,status_code,fulfilment,delivery_mode,items_total,vendor_discount,promo_discount,'
  + 'commission_pct,cancellable_until,rider_id,prep_time_min)';

export async function readOrder(orderId: string, token: string): Promise<OrderRow> {
  const result = await table('orders', `select=${ORDER_COLUMNS}&id=eq.${orderId}`, token);
  const row = Array.isArray(result.data) ? result.data[0] : null;
  if (!row) throw new Error(`order ${orderId} not readable: ${result.status} ${errorText(result)}`);
  return row as OrderRow;
}

/** The admin's own view of one order, which is where its short code comes from. */
export async function adminOrderCode(orderId: string, adminToken: string): Promise<string> {
  const result = await rpc('admin_order_row', { p_order_id: orderId }, adminToken);
  const code = result.data?.code;
  if (typeof code !== 'string') throw new Error(`admin_order_row gave no code: ${result.status} ${errorText(result)}`);
  return code;
}

/**
 * The rider's walk, at the API layer: the rider app has no browser build here.
 * One order can hold a part per vendor, and the order is only delivered once
 * every part is, so each part walks the three steps.
 */
export async function riderWalk(partIds: string[], orderId: string, adminToken: string): Promise<void> {
  const riderToken = await signIn(need('E2E_RIDER_EMAIL'), need('E2E_RIDER_PASSWORD'));
  const riderId = await userIdOf(riderToken);
  const assign = await rpc('admin_assign_rider', { p_order_id: orderId, p_rider_id: riderId }, adminToken);
  if (assign.status >= 300) throw new Error(`admin_assign_rider failed: ${assign.status} ${errorText(assign)}`);
  for (const partId of partIds) {
    for (const action of ['picked_up', 'on_the_way', 'delivered']) {
      const step = await rpc('rider_order_action', { p_part_id: partId, p_action: action }, riderToken);
      if (step.status >= 300) throw new Error(`rider_order_action ${action} failed: ${step.status} ${errorText(step)}`);
    }
  }
}

export interface LedgerRow {
  entry_type: string;
  account_type: string;
  account_id: string;
  amount: number;
  order_id: string | null;
}

export async function ledgerRowsForOrder(orderId: string, adminToken: string): Promise<LedgerRow[]> {
  const result = await table(
    'ledger_entries',
    `select=entry_type,account_type,account_id,amount,order_id&order_id=eq.${orderId}&order=entry_type`,
    adminToken,
  );
  if (result.status !== 200) throw new Error(`ledger_entries unreadable: ${result.status} ${errorText(result)}`);
  return (Array.isArray(result.data) ? result.data : []) as LedgerRow[];
}

/** An account's balance the way the server computes it: the sum of its entries. */
export async function ledgerBalance(
  accountType: 'vendor' | 'rider',
  accountId: string,
  adminToken: string,
): Promise<number> {
  const result = await table(
    'ledger_entries',
    `select=amount&account_type=eq.${accountType}&account_id=eq.${accountId}`,
    adminToken,
  );
  if (result.status !== 200) throw new Error(`ledger_entries unreadable: ${result.status} ${errorText(result)}`);
  const rows = (Array.isArray(result.data) ? result.data : []) as { amount: number }[];
  return rows.reduce((sum, row) => sum + Number(row.amount), 0);
}

/** A settings row, as the app reads it: the value is already JSON. */
export async function settingValue(key: string): Promise<unknown> {
  const result = await table('settings', `select=key,value&key=eq.${key}`);
  const row = Array.isArray(result.data) ? result.data[0] : null;
  if (!row) throw new Error(`no settings row for ${key}: ${result.status} ${errorText(result)}`);
  return row.value;
}

/** The display name the settlements screen will print for a person. */
export async function displayName(userId: string, adminToken: string): Promise<string> {
  const result = await table('users', `select=display_name&id=eq.${userId}`, adminToken);
  const row = Array.isArray(result.data) ? result.data[0] : null;
  return row?.display_name ?? '';
}

/**
 * The server's own door for a settings value, the one the admin screen uses.
 * The suite only calls it to put a value back the way it found it, so a run
 * that dies halfway does not leave the project changed.
 */
export async function setSetting(key: string, value: unknown, adminToken: string): Promise<void> {
  const result = await rpc('update_settings', { p_changes: { [key]: value } }, adminToken);
  if (result.status >= 300) throw new Error(`update_settings ${key} failed: ${result.status} ${errorText(result)}`);
}

export interface Quote {
  items_total: number;
  delivery_fee: number;
  total: number;
  mode: string;
  out_of_range: boolean;
  vendor_count: number;
  legs: { distance_km: number | string; gap_km: number | string | null }[];
}

/** The cart's own quote: the number the app shows before checkout. */
export async function quoteCart(
  customerToken: string,
  addressId: string | null,
  lines: { variant_id: string; quantity: number }[],
): Promise<Quote> {
  const result = await rpc('quote_cart', { p_address_id: addressId, p_lines: lines, p_fulfilment: 'delivery' }, customerToken);
  if (result.status !== 200 || !result.data) throw new Error(`quote_cart failed: ${result.status} ${errorText(result)}`);
  return result.data as Quote;
}

/** Every settings row the money legs need, as plain values. */
export async function settingsValues(keys: string[]): Promise<Record<string, unknown>> {
  const result = await table('settings', 'select=key,value');
  if (result.status !== 200) throw new Error(`settings unreadable: ${result.status} ${errorText(result)}`);
  const rows = (Array.isArray(result.data) ? result.data : []) as { key: string; value: unknown }[];
  const wanted = new Set(keys);
  const values: Record<string, unknown> = {};
  for (const row of rows) if (wanted.has(row.key)) values[row.key] = row.value;
  const missing = keys.filter((key) => !(key in values));
  if (missing.length > 0) throw new Error(`settings rows missing: ${missing.join(', ')}`);
  return values;
}

/**
 * The fixture kitchens tools/seed_ui_e2e_vendors.sh creates, each with one
 * purchasable variant, in slug order. A cart of `count` vendors is the first
 * `count` entries.
 */
export async function fixtureKitchens(count: number): Promise<VendorFixture[]> {
  const kitchens: VendorFixture[] = [];
  for (let n = 1; n <= count; n += 1) kitchens.push(await vendorFixture(`ui-e2e-kitchen-${n}`));
  return kitchens;
}

/** place_order with a cart of several vendors: the same call, more lines. */
export async function placeOrderWithLines(
  customerToken: string,
  addressId: string | null,
  lines: { variant_id: string; quantity: number }[],
): Promise<string> {
  const result = await rpc(
    'place_order',
    { p_address_id: addressId, p_lines: lines, p_promo_code: null, p_fulfilment: 'delivery' },
    customerToken,
  );
  const orderId = typeof result.data === 'string' ? result.data : null;
  if (!orderId) throw new Error(`place_order failed: ${result.status} ${errorText(result)}`);
  return orderId;
}
