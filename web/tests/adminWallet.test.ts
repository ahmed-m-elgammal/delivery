// The wallet queue at the level that needs no browser: what a row of the RPC
// becomes on screen, what a refusal becomes, and that both languages say the
// same things.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { arWallet } from '../src/i18n/ar-wallet.ts';
import { enWallet } from '../src/i18n/en-wallet.ts';

const { parseInbound, parseInboundList, parseOrderMatches, walletFailureFor, parsedFields } =
  await import('../src/features/admin-wallet/domain/wallet.ts');

const row = {
  id: 'm1',
  kind: 'incoming',
  rawText: 'تم استلام مبلغ 5 جنيه',
  receivedAt: '2026-12-21T13:34:10+02:00',
  messageAt: '2026-12-21T11:34:00.000Z',
  parseStatus: 'parsed',
  parseNotes: [],
  amountPiasters: 500,
  payerWallet: '01010073990',
  payerName: 'Abdelrahman W Elgammal',
  payeeWallet: '01025846123',
  balancePiasters: 507,
  reference: '027097061332',
  chain: 'ok',
  status: 'unmatched',
  matchKind: null,
  matchedOrderCode: null,
};

test('a row of the queue keeps the raw text and the parsed fields', () => {
  const m = parseInbound(row);
  assert.equal(m?.rawText, 'تم استلام مبلغ 5 جنيه');
  assert.equal(m?.amountPiasters, 500);
  assert.equal(m?.reference, '027097061332');
  assert.equal(m?.chain, 'ok');
});

test('a row without an id or a raw text is dropped, not guessed at', () => {
  assert.equal(parseInbound({ id: 'm1' }), null);
  assert.equal(parseInbound({ rawText: 'x' }), null);
  assert.equal(parseInbound(null), null);
});

test('a chain the server did not name reads as unknown', () => {
  assert.equal(parseInbound({ ...row, chain: 'weird' })?.chain, 'unknown');
});

test('the list is read from rows, and a missing list is empty', () => {
  assert.equal(parseInboundList({ rows: [row, row] }).length, 2);
  assert.deepEqual(parseInboundList(null), []);
  assert.deepEqual(parseInboundList({ rows: [{}] }), []);
});

test('an order found by the search keeps its code, total and status', () => {
  const orders = parseOrderMatches({
    rows: [{ id: 'o1', code: 'MK-7F3A2', totalPiasters: 500, statusCode: 'placed' }],
  });
  assert.deepEqual(orders, [{ id: 'o1', code: 'MK-7F3A2', totalPiasters: 500, status: 'placed' }]);
});

test('a refused call becomes a key, never a sentence', () => {
  assert.equal(walletFailureFor({ message: 'admin only' }), 'adminOnly');
  assert.equal(walletFailureFor({ message: 'this order is already paid' }), 'orderPaid');
  assert.equal(walletFailureFor({ message: 'this message is already matched' }), 'alreadyDecided');
  assert.equal(walletFailureFor({ message: 'say why it is dismissed' }), 'noReason');
  assert.equal(walletFailureFor({ message: 'order not found' }), 'notFound');
  assert.equal(walletFailureFor({ message: 'unavailable' }), 'unavailable');
  assert.equal(walletFailureFor({ message: 'something else' }), 'unknown');
});

test('every failure the screen can show has a line in both languages', () => {
  const failures = ['unavailable', 'adminOnly', 'notFound', 'alreadyDecided', 'orderPaid', 'noReason', 'unknown'];
  for (const failure of failures) {
    assert.ok(enWallet[`admin.wallet.failure.${failure}`], `en ${failure}`);
    assert.ok(arWallet[`admin.wallet.failure.${failure}`], `ar ${failure}`);
  }
});

test('the two dictionaries carry the same keys', () => {
  assert.deepEqual(Object.keys(enWallet).sort(), Object.keys(arWallet).sort());
});

test('a field the parser could not read is shown as missing, not as zero', () => {
  const m = parseInbound({ ...row, amountPiasters: null, reference: null });
  const fields = parsedFields(m!);
  assert.equal(fields.find((f) => f.key === 'amount')?.value, null);
  assert.equal(fields.find((f) => f.key === 'reference')?.value, null);
});
