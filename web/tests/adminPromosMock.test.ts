import assert from 'node:assert/strict';
import test from 'node:test';

import { DEMO_ADMIN_NAME, MockPromosRepository } from '../src/features/admin-promos/data/mock-promos-repository.ts';
import { PromosError } from '../src/features/admin-promos/data/promos-repository.ts';
import { emptyDraft, type PromoDraft } from '../src/features/admin-promos/domain/promos.ts';
import { addDays, cairoDayIso } from '../src/features/hours/domain/hours.ts';

const TODAY = cairoDayIso(Date.now());

/** A draft the server would accept, before the field under test is set. */
function draft(over: Partial<PromoDraft> = {}): PromoDraft {
  return { ...emptyDraft(TODAY), code: 'NEWCODE', value: '25', ...over };
}

/** The refusal a write raised, so a test can name it instead of catching blind. */
async function refusal(run: () => Promise<void>): Promise<string> {
  try {
    await run();
    return 'no error';
  } catch (error) {
    return error instanceof PromosError ? error.code : `not a PromosError: ${String(error)}`;
  }
}

test('the demo queue has a code waiting, so the decision can be shown', async () => {
  const repository = new MockPromosRepository();

  const rows = await repository.listVendor();

  assert.equal(rows[0].status, 'pending');
  assert.equal(rows[0].approvedByName, null);
  assert.ok(rows.some((row) => row.status === 'rejected'));
  assert.ok(rows.some((row) => row.status === 'active'));
  // the two rows whose approval the live build refuses
  assert.ok(rows.some((row) => row.status === 'pending' && row.appliesTo === 'delivery_fee'));
  assert.ok(rows.some((row) => row.status === 'pending' && Date.parse(row.expiresAt) < Date.now()));
});

test('approving records who approved, rejecting names nobody', async () => {
  const repository = new MockPromosRepository();
  const waiting = (await repository.listVendor()).find((row) => row.code === 'GRILL15');
  assert.ok(waiting);

  await repository.approve(waiting.id);

  const approved = (await repository.listVendor()).find((row) => row.id === waiting.id);
  assert.equal(approved?.status, 'active');
  assert.equal(approved?.approvedByName, DEMO_ADMIN_NAME);
  assert.notEqual(approved?.approvedByName, 'Marketak');

  const next = new MockPromosRepository();
  await next.reject(waiting.id);
  const rejected = (await next.listVendor()).find((row) => row.id === waiting.id);
  assert.equal(rejected?.status, 'rejected');
  assert.equal(rejected?.approvedByName, null);
});

test('the platform list keeps the codes the admin form writes', async () => {
  const repository = new MockPromosRepository();
  const before = await repository.list();

  await repository.save(draft({ code: 'NEWCODE', discountType: 'fixed', value: '25', endDay: addDays(TODAY, 12) }));

  const after = await repository.list();
  assert.equal(after.length, before.length + 1);
  assert.equal(after[0].code, 'NEWCODE');
  assert.equal(after[0].value, 2500);
  assert.equal(after[0].state, 'live');
});

test('a code shows the state its days give it, not live because it was saved', async () => {
  const repository = new MockPromosRepository();
  const start = (code: string) => repository.list().then((rows) => rows.find((row) => row.code === code)?.state);

  await repository.save(draft({ code: 'LATER', startDay: addDays(TODAY, 5), endDay: addDays(TODAY, 20) }));
  assert.equal(await start('LATER'), 'scheduled', 'a future start day is scheduled, as 0067 derives it');

  await repository.save(draft({ code: 'GONE', startDay: addDays(TODAY, -10), endDay: addDays(TODAY, -1) }));
  assert.equal(await start('GONE'), 'ended', 'a code past its last day has ended');

  await repository.save(draft({ code: 'NOW', startDay: TODAY, endDay: addDays(TODAY, 10) }));
  assert.equal(await start('NOW'), 'live');
});

test('a switched-off code stays off through an edit', async () => {
  const repository = new MockPromosRepository();
  const off = (await repository.list()).find((row) => row.code === 'FREEDEL');
  assert.ok(off);
  assert.equal(off.state, 'off');

  const { promoToDraft } = await import('../src/features/admin-promos/domain/promos.ts');
  await repository.save(promoToDraft(off));

  const after = (await repository.list()).find((row) => row.code === 'FREEDEL');
  assert.equal(after?.state, 'off', 'the server keeps the switch an edit does not touch');
});

test('approving a delivery-shaped vendor code is refused the way 0142 refuses it', async () => {
  const repository = new MockPromosRepository();
  const row = (await repository.listVendor()).find((one) => one.code === 'FREEDELV');
  assert.ok(row);

  assert.equal(await refusal(() => repository.approve(row.id)), 'promo_products_only');

  const after = (await repository.listVendor()).find((one) => one.id === row.id);
  assert.equal(after?.status, 'pending', 'a refused approval leaves the code waiting');
  assert.equal(after?.approvedByName, null);
});

test('approving a code whose last day passed is refused', async () => {
  const repository = new MockPromosRepository();
  const row = (await repository.listVendor()).find((one) => one.code === 'OLDCODE');
  assert.ok(row);

  assert.equal(await refusal(() => repository.approve(row.id)), 'promo_expired');
  assert.equal((await repository.listVendor()).find((one) => one.id === row.id)?.status, 'pending');
});

test('a decision on a code that is not waiting is refused, not dropped', async () => {
  const repository = new MockPromosRepository();
  const rows = await repository.listVendor();
  const live = rows.find((one) => one.status === 'active');
  const refused = rows.find((one) => one.status === 'rejected');
  assert.ok(live && refused);

  assert.equal(await refusal(() => repository.approve(live.id)), 'promo_not_pending');
  assert.equal(await refusal(() => repository.reject(refused.id)), 'promo_not_pending');
  assert.equal(await refusal(() => repository.approve('demo-nope')), 'promo_not_found');
  assert.equal(await refusal(() => repository.reject('demo-nope')), 'promo_not_found');
});

test('a save the server would refuse is refused here too', async () => {
  const repository = new MockPromosRepository();

  // the code index is on upper(code) and covers every source
  assert.equal(await refusal(() => repository.save(draft({ code: 'welcome10' }))), 'promo_code_taken');
  assert.equal(await refusal(() => repository.save(draft({ code: 'MARKET5' }))), 'promo_code_taken');

  // a fixed discount is money: zero is not an amount
  assert.equal(
    await refusal(() => repository.save(draft({ code: 'ZERO', discountType: 'fixed', value: '0' }))),
    'promo_value_invalid',
  );
  assert.equal(await refusal(() => repository.save(draft({ code: 'TEXT', value: 'ten' }))), 'promo_value_invalid');

  assert.equal(
    await refusal(() =>
      repository.save(draft({ code: 'BACKWARDS', startDay: TODAY, endDay: addDays(TODAY, -3) })),
    ),
    'promo_dates_invalid',
  );

  // nothing above landed
  const codes = (await repository.list()).map((row) => row.code);
  assert.ok(!codes.includes('ZERO') && !codes.includes('TEXT') && !codes.includes('BACKWARDS'));
});

test('a code that has ended cannot be switched on, and an unknown one is named', async () => {
  const repository = new MockPromosRepository();
  await repository.save(draft({ code: 'GONE', startDay: addDays(TODAY, -10), endDay: addDays(TODAY, -1) }));
  const gone = (await repository.list()).find((row) => row.code === 'GONE');
  assert.ok(gone);

  assert.equal(await refusal(() => repository.setActive(gone.id, true)), 'promo_expired');
  assert.equal(await refusal(() => repository.setActive('demo-nope', true)), 'promo_not_found');
});

test('the platform list is a copy, so a page that sorts it does not reorder the store', async () => {
  const repository = new MockPromosRepository();
  const before = await repository.list();

  before.length = 0;

  const after = await repository.list();
  assert.equal(after.length, 2);
  assert.deepEqual(
    after.map((row) => row.code),
    ['WELCOME10', 'FREEDEL'],
  );
});
