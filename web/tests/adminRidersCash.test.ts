// Two screens, one number. The riders screen used to add the queue up itself,
// so it printed 580 EGP while the cash screen printed 790 EGP for the same
// money, and the 210 in the gap belonged to a settlement account the queue
// never listed: he could not be named, let alone chased, from Riders.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { createElement } from 'react';
import type { AdminRider } from '../src/features/admin-riders/domain/riders.ts';
import type { AdminRidersState } from '../src/features/admin-riders/presentation/useAdminRiders.ts';
import type { SettlementAccount } from '../src/features/admin-settlements/domain/settlements.ts';
import { accountsOwing, applyCashBalances } from '../src/features/admin-riders/presentation/plain-riders.ts';
import { totalOutstanding } from '../src/features/admin-settlements/domain/settlements.ts';
import './harness/register.mjs';

const { renderScreen } = await import('./harness/render.ts');
const { RidersView } = await import(
  '../src/features/admin-riders/presentation/components/RidersView.tsx'
);

const account = (id: string, ar: string, en: string, balance: number): SettlementAccount => ({
  accountId: id,
  nameAr: ar,
  nameEn: en,
  balancePiasters: balance,
  lastSettledAt: null,
});

const rider = (id: string, name: string, over: Partial<AdminRider> = {}): AdminRider => ({
  userId: id,
  name,
  email: `${id}@example.test`,
  phone: '',
  status: 'approved',
  vendorId: null,
  vendorNameAr: '',
  vendorNameEn: '',
  isOnline: false,
  owesPiasters: 0,
  ...over,
});

// The demo's own case: 485 + 210 + 95, and the 210 has no rider row.
const accounts = [
  account('r2', 'محمود سالم', 'Mahmoud Salem', 48_500),
  account('r6', 'أحمد فتحي', 'Ahmed Fathy', 21_000),
  account('r3', 'كريم عادل', 'Karim Adel', 9_500),
  account('r5', 'مصطفى كامل', 'Mostafa Kamel', -7_500),
];
const riders = [rider('r2', 'Mahmoud Salem'), rider('r3', 'Karim Adel'), rider('r1', 'Hoda Mostafa')];

function readyState(): AdminRidersState {
  const withCash = applyCashBalances(riders, accounts);
  return {
    status: 'ready',
    stale: false,
    visible: withCash,
    vendors: [],
    counts: { all: 3, requested: 0, approved: 3, rejected: 0, revoked: 0 },
    holding: totalOutstanding(accounts),
    cashAccounts: accounts,
    filter: 'all',
    query: '',
    busyId: null,
    creating: false,
    error: null,
    setFilter: () => {},
    setQuery: () => {},
    decide: async () => {},
    link: async () => {},
    create: async () => true,
    stoppedFor: () => null,
    reload: () => {},
  };
}

test('each row shows the settlement account figure, and a rider with no account holds nothing', () => {
  const withCash = applyCashBalances(riders, accounts);
  assert.equal(withCash.find((row) => row.userId === 'r2')?.owesPiasters, 48_500);
  assert.equal(withCash.find((row) => row.userId === 'r3')?.owesPiasters, 9_500);
  assert.equal(withCash.find((row) => row.userId === 'r1')?.owesPiasters, 0);
});

test('the ranked list is the rows the total is made of, including the account with no rider row', () => {
  const bars = accountsOwing(accounts, (row) => row.nameEn);
  assert.deepEqual(
    bars.map((bar) => [bar.label, bar.value]),
    [
      ['Mahmoud Salem', 48_500],
      ['Ahmed Fathy', 21_000],
      ['Karim Adel', 9_500],
    ],
  );
  assert.equal(
    bars.reduce((sum, bar) => sum + bar.value, 0),
    totalOutstanding(accounts),
  );
});

test('the riders screen prints the cash screen total, and names the account the queue never listed', () => {
  const en = renderScreen(createElement(RidersView, { state: readyState() }), 'en');
  assert.match(en, /Cash with riders/);
  assert.match(en, /790 EGP/);
  assert.match(en, /Ahmed Fathy/);
  assert.match(en, /210 EGP/);
  // Arabic prints its own unit and digits, so the name and the label carry the
  // assertion there: the same rows, in the other language.
  const ar = renderScreen(createElement(RidersView, { state: readyState() }), 'ar');
  assert.match(ar, /كاش مع الطيارين/);
  assert.match(ar, /أحمد فتحي/);
});

test('the demo build keeps the two screens on the same ids and the same total', async () => {
  const { demoRidersRepository } = await import('../src/features/admin-riders/data/demo-riders-repository.ts');
  const { demoSettlementsRepository } = await import(
    '../src/features/admin-settlements/data/demo-settlements-repository.ts'
  );
  const list = await demoRidersRepository.list();
  const cash = await demoSettlementsRepository.accounts('rider');
  assert.equal(totalOutstanding(cash), 79_000);
  const withCash = applyCashBalances(list, cash);
  assert.equal(withCash.find((row) => row.userId === 'r2')?.owesPiasters, 48_500);
  assert.equal(withCash.find((row) => row.userId === 'r3')?.owesPiasters, 9_500);
  // the person the audit found: cash, no row in the queue
  assert.ok(cash.some((row) => row.accountId === 'r6' && row.balancePiasters === 21_000));
  assert.ok(!list.some((row) => row.userId === 'r6'));
});
