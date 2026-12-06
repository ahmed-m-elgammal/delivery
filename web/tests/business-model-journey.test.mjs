// The journey itself, run against a fake backend that behaves like the real
// one, then corrupted in six ways. This is what shows the journey's checks can
// fail; it is not evidence about the real backend, which only the test project
// run is. The fake computes the same figures 0028 writes, so a corruption here
// is the same defect a real run would have to catch.
import assert from 'node:assert/strict';
import test from 'node:test';

process.env.SUPABASE_URL = 'https://example.supabase.co';
process.env.SUPABASE_PUBLISHABLE_KEY = 'not-a-real-key';
process.env.SUPABASE_PROJECT_REF = 'example';
process.env.E2E_RIDER_EMAIL = 'e2e-rider@marketak.test';
process.env.E2E_RIDER_PASSWORD = 'not-a-real-password';
process.env.E2E_VENDOR_EMAIL = 'e2e-vendor@marketak.test';
process.env.E2E_VENDOR_PASSWORD = 'not-a-real-password';
const { runBusinessModelJourney } = await import('../scripts/order-e2e/business-model.mjs');

const ITEMS = 10000;
const FEE = 2500;
const PROMO_PCT = 10;
const COMMISSION_PCT = 25;
const RIDER = 'rider-a';

function fakeBackend(broken = '') {
  const s = {
    order: null,
    part: null,
    status: 'placed',
    assigned: false,
    ledger: [],
    settlements: [],
    nextId: 100,
  };
  // an earlier leg's money, so the all-time figures are not zero and the
  // journey's deltas are exercised: collected 5000, earned 1000, handed in 3000,
  // which leaves 1000 piasters on the account before this order. A journey that
  // read the all-time balance as the cash to hand in would report a 1000-piaster
  // gap that is not there.
  s.ledger.push(
    { id: 1, entry_type: 'cash_collected', account_type: 'rider', account_id: RIDER, amount: 5000, order_id: 'old' },
    { id: 2, entry_type: 'rider_earning', account_type: 'rider', account_id: RIDER, amount: -1000, order_id: 'old' },
    { id: 3, entry_type: 'settlement', account_type: 'rider', account_id: RIDER, amount: -3000, order_id: null },
  );
  s.settlements.push({ id: 1, amount: 3000, account_id: RIDER });

  const riderRows = () => s.ledger.filter((r) => r.account_type === 'rider' && r.account_id === RIDER);
  const statement = () => {
    const rows = riderRows();
    return {
      balance: rows.reduce((n, r) => n + r.amount, 0),
      earned: -rows.filter((r) => r.entry_type === 'rider_earning').reduce((n, r) => n + r.amount, 0),
      collected: rows.filter((r) => r.entry_type === 'cash_collected').reduce((n, r) => n + r.amount, 0),
      handed_in: -rows.filter((r) => r.entry_type === 'settlement' && r.amount < 0)
        .reduce((n, r) => n + r.amount, 0),
      paid_out: rows.filter((r) => r.entry_type === 'settlement' && r.amount > 0)
        .reduce((n, r) => n + r.amount, 0),
      rows: [],
    };
  };
  const promoDiscount = Math.round((ITEMS * PROMO_PCT) / 100);
  const charged = ITEMS + FEE - promoDiscount;
  const commission = Math.round((FEE * COMMISSION_PCT) / 100);
  const earning = FEE - commission;
  const cash = ITEMS - promoDiscount + FEE;

  const writeLedger = () => {
    const rows = [
      { entry_type: 'vendor_food_due', account_type: 'vendor', amount: ITEMS },
      { entry_type: 'cash_collected', account_type: 'rider', amount: broken === 'cash_short' ? cash - 100 : cash },
      { entry_type: 'rider_earning', account_type: 'rider', amount: -earning },
      { entry_type: 'platform_fee', account_type: 'platform', amount: commission },
    ];
    if (broken !== 'promo_off_books') {
      rows.push({ entry_type: 'promo_cost', account_type: 'platform', amount: -promoDiscount });
    }
    if (broken === 'leak') rows[0].amount += 1;
    for (const r of rows) {
      s.ledger.push({ id: s.nextId++, ...r, account_id: r.account_type === 'rider' ? RIDER : 'acct', order_id: 'order-1' });
    }
  };

  const io = {
    report: (step, ok, observed) => io.reports.push({ step, ok, observed }),
    reports: [],
    signIn: async () => 'token',
    req: async () => ({ status: 200, data: { id: RIDER } }),
    rpc: async (name, params) => {
      switch (name) {
        case 'quote_cart': return { status: 200, data: { delivery_fee: FEE, items_total: ITEMS } };
        case 'place_order':
          s.order = { id: 'order-1' };
          s.part = { id: 'part-1' };
          return { status: 200, data: 'order-1' };
        case 'vendor_board':
          return { status: 200, data: { parts: broken === 'no_vendor_board' ? [] : [{ part_id: 'part-1' }] } };
        case 'vendor_board_card':
          return {
            status: 200,
            data: {
              part_id: 'part-1', status: s.status, total_piasters: ITEMS,
              ...(s.assigned ? { rider: { name: 'E2E rider' } } : {}),
            },
          };
        case 'vendor_order_action':
          s.status = params.p_action === 'accept' ? 'accepted' : 'ready';
          return { status: 200, data: {} };
        case 'rider_orders':
          return {
            status: 200,
            data: {
              orders: s.assigned ? [{
                part_id: 'part-1',
                items_piasters: ITEMS,
                delivery_fee_piasters: FEE,
                cash_to_collect_piasters: charged,
                ...(broken === 'rider_sees_earning' ? { rider_earning_piasters: earning } : {}),
              }] : [],
            },
          };
        case 'admin_assign_rider':
          s.assigned = true;
          return { status: 200, data: {} };
        case 'rider_order_action':
          s.status = params.p_action;
          if (params.p_action === 'delivered') writeLedger();
          return { status: 200, data: {} };
        case 'rider_statement': return { status: 200, data: statement() };
        case 'admin_settle': {
          const bal = statement().balance;
          if (params.p_amount > bal) return { status: 400, data: { message: 'admin_money:exceeds_balance' } };
          s.settlements.push({ id: s.nextId, amount: params.p_amount, account_id: params.rider ?? params.p_account });
          s.ledger.push({
            id: s.nextId++, entry_type: 'settlement', account_type: 'rider',
            account_id: params.p_account, amount: -params.p_amount, order_id: null,
          });
          return { status: 200, data: 'settlement-id' };
        }
        default: return { status: 404, data: { message: `no rpc ${name}` } };
      }
    },
    table: async (name, query) => {
      const desc = query.includes('order=id.desc');
      switch (name) {
        case 'item_variants': return { status: 200, data: [{ id: 'variant-1', price: ITEMS }] };
        case 'orders':
          return {
            status: 200,
            data: s.order ? [{
              id: 'order-1', items_total: ITEMS, delivery_fee_total: FEE,
              discount_total: promoDiscount, delivery_discount: 0,
              total_payable: charged, payment_method: 'cash', promo_id: 'promo-1',
              derived_status: s.status,
            }] : [],
          };
        case 'order_parts':
          return {
            status: 200,
            data: s.part ? [{
              id: 'part-1', vendor_id: 'vendor-1', branch_id: 'branch-1', status_code: s.status,
              fulfilment: 'delivery', delivery_mode: 'platform_riders',
              rider_id: s.assigned ? RIDER : null, items_total: ITEMS, vendor_discount: 0,
              promo_discount: promoDiscount, commission_pct: COMMISSION_PCT,
            }] : [],
          };
        case 'promos':
          return { status: 200, data: [{ code: 'E2E10', funded_by: 'platform', discount_type: 'percent', value: PROMO_PCT }] };
        case 'ledger_entries':
          return { status: 200, data: s.ledger.filter((r) => r.order_id === 'order-1') };
        case 'settlements': {
          const rows = s.settlements.filter((r) => r.account_id === RIDER);
          return { status: 200, data: desc ? [...rows].reverse() : rows };
        }
        case 'settings': return { status: 200, data: [{ value: COMMISSION_PCT }] };
        default: return { status: 404, data: [] };
      }
    },
  };
  return io;
}

const failed = (io) => io.reports.filter((r) => !r.ok);

test('a backend that follows the fee rules reconciles, and every check passes', async () => {
  const io = fakeBackend();
  const result = await runBusinessModelJourney(
    { adminToken: 'a', customerToken: 'c', addressId: 'addr', variantId: 'variant-1' }, io,
  );
  assert.deepEqual(failed(io), []);
  assert.equal(result.charged, ITEMS + FEE - 1000);
  assert.equal(result.vendorFoodDue + result.riderEarning + result.platformFee + result.promoCost, result.charged);
  assert.equal(result.handIn, result.cashCollected - result.riderEarning);
  assert.equal(result.result.residual, 0);
});

for (const [mutation, claim] of [
  ['leak', 'ONE ORDER RECONCILES'],
  ['promo_off_books', 'promo_cost is exactly'],
  ['cash_short', 'cash_collected is exactly'],
  ['rider_sees_earning', 'no field tells him what he earns'],
  ['no_vendor_board', 'sees the order before accepting'],
]) {
  test(`the journey catches: ${mutation}`, async () => {
    const io = fakeBackend(mutation);
    await runBusinessModelJourney(
      { adminToken: 'a', customerToken: 'c', addressId: 'addr', variantId: 'variant-1' }, io,
    );
    const hits = failed(io).filter((r) => r.step.includes(claim));
    assert.ok(hits.length > 0, `expected a failing check for "${claim}", got ${JSON.stringify(failed(io))}`);
  });
}

test('an account that already held money reconciles on the delta, not the balance', async () => {
  const io = fakeBackend();
  const result = await runBusinessModelJourney(
    { adminToken: 'a', customerToken: 'c', addressId: 'addr', variantId: 'variant-1' }, io,
  );
  // 1000 piasters were already on the account, so the cash to hand in is the
  // order's own cash minus the order's earning, not the statement balance
  assert.equal(result.handIn, result.cashCollected - result.riderEarning);
  assert.equal(result.result.cashResidual, 0);
  assert.deepEqual(failed(io), []);
});

test('a leak reports its exact size, not just a red line', async () => {
  const io = fakeBackend('leak');
  const result = await runBusinessModelJourney(
    { adminToken: 'a', customerToken: 'c', addressId: 'addr', variantId: 'variant-1' }, io,
  );
  assert.equal(result.result.residual, -1);
  const line = failed(io).find((r) => r.step.includes('ONE ORDER RECONCILES'));
  assert.match(line.observed, /GAP: paid minus parts = -1/);
});
