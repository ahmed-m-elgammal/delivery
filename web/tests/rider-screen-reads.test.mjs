// Checker tests only. Synthetic HTTP data does not prove the backend.
import assert from 'node:assert/strict';
import test from 'node:test';

process.env.SUPABASE_URL = 'https://example.supabase.co';
process.env.SUPABASE_PUBLISHABLE_KEY = 'not-a-real-key';
process.env.SUPABASE_PROJECT_REF = 'example';
const { checkRiderScreens } = await import('../scripts/order-e2e/rider-screen-reads.mjs');
const ctx = { riderToken: 'r', riderId: 'rider-a', adminToken: 'a',
  customerToken: 'c', phase: 'checker test' };

function harness(broken = '') {
  const entries = Array.from({ length: 35 }, (_, i) => ({ id: 35 - i,
    entry_type: 'cash_collected', amount: 101 + i }));
  const balance = entries.reduce((n, r) => n + r.amount, 0);
  const profile = [{ display_name: 'Test Rider', phone: '0100', deletion_requested_at: null }];
  const reports = [];
  const calls = [];
  return { reports, calls, io: {
    report: (step, ok, observed) => reports.push({ step, ok, observed }),
    rpc: async (name, params, token) => {
      assert.equal(name, 'rider_statement');
      calls.push({ params, token });
      if (token !== 'r') return { status: broken === 'permission' ? 200 : 403,
        data: broken === 'permission' ? { balance: 0, rows: [] } : {} };
      let rows = entries.filter((r) => params.p_before === null || r.id < params.p_before)
        .slice(0, params.p_limit);
      if (broken === 'paging' && params.p_before !== null) rows = entries.slice(0, 5);
      return { status: 200, data: {
        balance: broken === 'balance' ? balance * 10 : balance, rows } };
    },
    table: async (name, query, token) => {
      if (name === 'users') {
        if (query === 'select=id') return { status: 200, data:
          broken === 'profileRLS' ? [{ id: 'rider-a' }, { id: 'other' }] : [{ id: 'rider-a' }] };
        return { status: 200, data: broken === 'profile' && token === 'r'
          ? [{ ...profile[0], phone: 'wrong' }] : profile };
      }
      assert.equal(name, 'ledger_entries');
      if (token === 'a') return { status: 200, data: entries };
      const rows = entries.map((r) => ({ ...r, account_id: 'rider-a', account_type: 'rider' }));
      if (broken === 'ledgerRLS') rows.push({ ...rows[0], account_id: 'rider-b' });
      return { status: 200, data: rows };
    },
  } };
}

test('checker accepts 35 real-shaped rows across the 30-row page boundary', async () => {
  const h = harness();
  await checkRiderScreens(ctx, h.io);
  assert.equal(h.reports.length, 6);
  assert.ok(h.reports.every((r) => r.ok), JSON.stringify(h.reports));
  assert.ok(h.calls.some((c) => c.params.p_before === 6));
  assert.ok(h.reports.some((r) => r.observed.includes('over-30 case exercised')));
});

for (const [mutation, claim] of [
  ['balance', 'complete balance'], ['profile', 'profile fields'],
  ['profileRLS', 'another person'], ['ledgerRLS', 'direct ledger RLS'],
  ['paging', 'pages exactly match'], ['permission', 'anonymous and customer'],
]) {
  test(`checker rejects ${mutation} corruption`, async () => {
    const h = harness(mutation);
    await checkRiderScreens(ctx, h.io);
    assert.ok(h.reports.some((r) => r.step.includes(claim) && !r.ok),
      JSON.stringify(h.reports));
  });
}
