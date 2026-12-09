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
  vendor_id: string;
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
  promo_id: string | null;
  delivery_discount: number;
  order_parts: PartRow[];
}

const ORDER_COLUMNS =
  'id,derived_status,placed_at,items_total,delivery_fee_total,total_payable,payment_method,promo_id,delivery_discount,'
  + 'order_parts(id,vendor_id,status_code,fulfilment,delivery_mode,items_total,vendor_discount,promo_discount,'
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

/**
 * The vendor's side of the order, at the API layer: accept, then mark ready, so
 * the parts are there for the rider to pick up. Every kitchen in the fixture is
 * a member of the same e2e vendor login (tools/seed_ui_e2e_vendors.sh), which is
 * what lets one token walk all of them.
 */
export async function vendorWalk(partIds: string[]): Promise<void> {
  const vendorToken = await signIn(need('E2E_VENDOR_EMAIL'), need('E2E_VENDOR_PASSWORD'));
  for (const partId of partIds) {
    for (const action of ['accept', 'ready']) {
      const step = await rpc('vendor_order_action', { p_part_id: partId, p_action: action }, vendorToken);
      if (step.status >= 300) throw new Error(`vendor_order_action ${action} failed: ${step.status} ${errorText(step)}`);
    }
  }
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

/** The code the checkout prices: what the app asks before it charges. */
export async function pricePromo(
  customerToken: string,
  code: string,
  items: { vendor_id: string; line_total: number }[],
  deliveryFee: number,
): Promise<{ valid: boolean; error?: string; discount_products?: number; discount_delivery?: number; discount_total?: number; funded_by?: string }> {
  const result = await rpc(
    'price_cart_promo',
    { p_code: code, p_items: items, p_delivery_fee: deliveryFee, p_vendor_discount: 0 },
    customerToken,
  );
  if (result.status !== 200 || !result.data) throw new Error(`price_cart_promo failed: ${result.status} ${errorText(result)}`);
  return result.data;
}

/** place_order with a promo code, which is what checkout sends. */
export async function placeOrderWithPromo(
  customerToken: string,
  addressId: string | null,
  variantId: string,
  code: string,
  quantity = 1,
): Promise<string> {
  const result = await rpc(
    'place_order',
    {
      p_address_id: addressId,
      p_lines: [{ variant_id: variantId, quantity }],
      p_promo_code: code,
      p_fulfilment: 'delivery',
    },
    customerToken,
  );
  const orderId = typeof result.data === 'string' ? result.data : null;
  if (!orderId) throw new Error(`place_order with ${code} failed: ${result.status} ${errorText(result)}`);
  return orderId;
}

/** The display name the settlements screen will print for a person. */
export async function displayName(userId: string, adminToken: string): Promise<string> {
  const result = await table('users', `select=display_name&id=eq.${userId}`, adminToken);
  const row = Array.isArray(result.data) ? result.data[0] : null;
  return row?.display_name ?? '';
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
