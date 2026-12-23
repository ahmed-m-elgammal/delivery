import assert from 'node:assert/strict';
import { test } from 'node:test';
import {
  boundsFor,
  cardChanges,
  definitionOf,
  draftFor,
  fieldError,
  parseCheckoutStatus,
  parseRuleRows,
  parseSettingRows,
  stateOf,
  usageRows,
  WALLET_KEYS,
  type WalletKey,
} from '../src/features/admin-wallets/domain/wallets.ts';
import { createMockWalletsRepository } from '../src/features/admin-wallets/data/mock-wallets-repository.ts';

const RULES = parseRuleRows([
  { key: 'wallet_payment_number', kind: 'phone', min_value: null, max_value: null, nullable: false },
  { key: 'wallet_payment_ussd_template', kind: 'template', min_value: null, max_value: null, nullable: false },
  { key: 'wallet_overflow_number', kind: 'phone', min_value: null, max_value: null, nullable: true },
  { key: 'wallet_customer_payments_enabled', kind: 'bool', min_value: null, max_value: null, nullable: false },
  { key: 'wallet_daily_cap', kind: 'piasters', min_value: 0, max_value: 100000000, nullable: false },
  { key: 'wallet_monthly_cap', kind: 'piasters', min_value: 0, max_value: '1000000000', nullable: false },
]);

const item = (key: string): WalletKey => {
  const found = WALLET_KEYS.find((entry) => entry.key === key);
  assert.ok(found, key);
  return found;
};

test('the tab edits exactly the keys the migrations seed, and nothing else', () => {
  assert.deepEqual(
    WALLET_KEYS.map((entry) => entry.key),
    [
      'wallet_payment_number',
      'wallet_payment_ussd_template',
      'wallet_overflow_number',
      'wallet_customer_payments_enabled',
      'wallet_daily_cap',
      'wallet_monthly_cap',
    ],
  );
});

test('a rule row is read as it comes back from PostgREST, strings included', () => {
  assert.equal(RULES.wallet_daily_cap.kind, 'piasters');
  assert.equal(RULES.wallet_daily_cap.max, 100000000);
  // a numeric too large for a float arrives as a string
  assert.equal(RULES.wallet_monthly_cap.max, 1000000000);
  assert.equal(RULES.wallet_overflow_number.nullable, true);
  assert.equal(RULES.wallet_payment_number.min, null);
});

test('a key with no rule has no field, so the tab never offers one that cannot save', () => {
  assert.equal(definitionOf(item('wallet_daily_cap'), undefined), null);
  const definition = definitionOf(item('wallet_daily_cap'), RULES.wallet_daily_cap);
  assert.ok(definition);
  assert.equal(definition.kind, 'piasters');
  assert.equal(definition.min, 0);
  assert.equal(definition.max, 100000000);
});

test('bounds are shown in pounds, because the field is typed in pounds', () => {
  assert.deepEqual(boundsFor(item('wallet_daily_cap'), RULES.wallet_daily_cap), {
    min: '0',
    max: '1000000',
  });
  // a phone number has no bounds to print
  assert.equal(boundsFor(item('wallet_payment_number'), RULES.wallet_payment_number), null);
});

test('a cap is typed in pounds and saved as whole piasters', () => {
  const draft = draftFor(item('wallet_daily_cap'), {}, { wallet_daily_cap: 6000000 }, RULES);
  assert.equal(draft, '60000');
  const { changes, invalid } = cardChanges('limits', { wallet_daily_cap: '75000.50' }, {}, RULES);
  assert.equal(invalid, false);
  assert.deepEqual(changes, { wallet_daily_cap: 7500050 });
});

test('a value outside the rule is refused before it reaches the server', () => {
  assert.equal(fieldError(item('wallet_daily_cap'), '1000001', RULES), 'range');
  assert.equal(fieldError(item('wallet_daily_cap'), 'abc', RULES), 'invalid');
  assert.equal(fieldError(item('wallet_daily_cap'), '', RULES), 'required');
  assert.equal(fieldError(item('wallet_daily_cap'), '60000', RULES), null);
});

test('the USSD code is dialled as typed, and refused without both holes', () => {
  const template = item('wallet_payment_ussd_template');
  assert.equal(RULES.wallet_payment_ussd_template.kind, 'template');
  assert.equal(fieldError(template, '*9*7*{price}*{number}#', RULES), null);
  assert.equal(fieldError(template, '*9*7*{price}#', RULES), 'invalid');
  assert.equal(fieldError(template, '*9*7*{number}#', RULES), 'invalid');
  assert.equal(fieldError(template, '', RULES), 'required');
  assert.equal(fieldError(template, `*9*${'7'.repeat(120)}*{price}*{number}#`, RULES), 'invalid');
  // no digit folding and no comma stripping: the string is what the phone sends
  const saved = cardChanges('numbers', { wallet_payment_ussd_template: '*9*7*{price}*{number}#' }, {}, RULES);
  assert.deepEqual(saved.changes, { wallet_payment_ussd_template: '*9*7*{price}*{number}#' });
});

test('the second number can be cleared, the first cannot', () => {
  const cleared = cardChanges('numbers', { wallet_overflow_number: '' }, { wallet_overflow_number: '01098765432' }, RULES);
  assert.equal(cleared.invalid, false);
  assert.deepEqual(cleared.changes, { wallet_overflow_number: null });
  const emptied = cardChanges('numbers', { wallet_payment_number: '' }, {}, RULES);
  assert.equal(emptied.invalid, true);
  assert.deepEqual(emptied.changes, {});
});

test('only the fields that differ from the saved value are sent', () => {
  const { changes, invalid } = cardChanges(
    'numbers',
    { wallet_payment_number: '01025846123', wallet_overflow_number: '01098765432' },
    { wallet_payment_number: '01025846123', wallet_overflow_number: null },
    RULES,
  );
  assert.equal(invalid, false);
  assert.deepEqual(changes, { wallet_overflow_number: '01098765432' });
});

test('the figures keep what the server sent, and a malformed answer is no figures', () => {
  const status = parseCheckoutStatus({
    enabled: false,
    offersWallet: true,
    reason: 'ok',
    wallets: [
      {
        wallet: '01025846123',
        dayReceivedPiasters: 4150000,
        dayRemainingPiasters: 1850000,
        monthReceivedPiasters: 12400000,
        monthRemainingPiasters: 7600000,
        acceptsMore: true,
        monthFull: false,
      },
      { wallet: null, dayReceivedPiasters: 1 },
    ],
  });
  assert.ok(status);
  assert.equal(status.enabled, false);
  assert.equal(status.wallets.length, 1);
  assert.equal(status.wallets[0].dayReceived, 4150000);
  assert.equal(status.wallets[0].monthRemaining, 7600000);
  assert.equal(stateOf(status.wallets[0]), 'accepting');
  assert.equal(stateOf({ ...status.wallets[0], acceptsMore: false, monthFull: false }), 'fullDay');
  assert.equal(stateOf({ ...status.wallets[0], acceptsMore: false, monthFull: true }), 'fullMonth');
  assert.equal(parseCheckoutStatus({ offersWallet: true }), null);
  assert.equal(parseCheckoutStatus(null), null);
});

test('a number that is not in the settings has no figures, and is not invented', () => {
  const status = parseCheckoutStatus({
    enabled: true,
    offersWallet: true,
    reason: 'ok',
    wallets: [
      {
        wallet: '01025846123',
        dayReceivedPiasters: 0,
        dayRemainingPiasters: 6000000,
        monthReceivedPiasters: 0,
        monthRemainingPiasters: 20000000,
        acceptsMore: true,
        monthFull: false,
      },
    ],
  });
  const rows = usageRows({ wallet_payment_number: '01025846123', wallet_overflow_number: null }, status);
  assert.equal(rows.length, 2);
  assert.equal(rows[0].usage?.dayRemaining, 6000000);
  assert.equal(rows[1].wallet, null);
  assert.equal(rows[1].usage, null);
});

test('settings rows are read into values, and a malformed row is dropped', () => {
  const values = parseSettingRows([
    { key: 'wallet_daily_cap', value: 6000000 },
    { key: 'wallet_overflow_number', value: null },
    { key: 'wallet_customer_payments_enabled', value: false },
    { key: 42, value: 1 },
    null,
  ]);
  assert.deepEqual(values, {
    wallet_daily_cap: 6000000,
    wallet_overflow_number: null,
    wallet_customer_payments_enabled: false,
  });
});

test('the demo seam saves what a card sends and reads it back', async () => {
  const repository = createMockWalletsRepository();
  const before = await repository.load();
  assert.equal(before.values['wallet_daily_cap'], 6000000);
  assert.equal(before.rules['wallet_daily_cap'].max, 100000000);
  await repository.save({ wallet_daily_cap: 7500000 });
  const after = await repository.load();
  assert.equal(after.values['wallet_daily_cap'], 7500000);
  assert.equal(after.values['wallet_payment_number'], before.values['wallet_payment_number']);
});
