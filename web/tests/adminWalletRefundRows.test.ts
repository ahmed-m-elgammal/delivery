// The ledger's refund rows: what they say about the money, what they offer, and
// what they must not claim. The row carries the state (0276); the screen only
// draws it.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import './harness/register.mjs';

const { renderScreen } = await import('./harness/render.ts');
const { createElement } = await import('react');
const { WalletView } = await import(
  '../src/features/admin-wallet/presentation/components/WalletView.tsx'
);
const { parseLedgerPage, refundStillOwed, walletRefusalFor } = await import(
  '../src/features/admin-wallet/domain/wallet.ts'
);
const { arWallet } = await import('../src/i18n/ar-wallet.ts');
const { enWallet } = await import('../src/i18n/en-wallet.ts');

const at = '2026-12-21T13:34:10+02:00';

function message(over: Record<string, unknown> = {}) {
  return {
    id: 'm1',
    kind: 'incoming',
    senderId: '01010073990',
    rawText: 'تم استلام مبلغ 7.50 جنيه من 01010073990',
    receivedAt: at,
    messageAt: at,
    parseStatus: 'parsed',
    parseNotes: [],
    amountPiasters: 750,
    payerWallet: '01010073990',
    payerName: 'Abdelrahman W Elgammal',
    payeeWallet: '01025846123',
    balancePiasters: 507,
    reference: '027097061332',
    chain: 'ok' as const,
    outcome: 'refund' as const,
    wallet: '01025846123',
    walletUnconfigured: false,
    simNumber: 1,
    recipientWallet: null,
    status: 'matched',
    matchKind: 'reference',
    matchedOrderCode: 'MK-000412',
    refundOwedAt: at,
    refundedAt: null,
    refundClaimId: 'c1',
    refundNote: null,
    ...over,
  };
}

type State = Parameters<typeof WalletView>[0]['state'];

function state(over: Partial<State> = {}): State {
  return {
    status: 'ready',
    rows: [message()],
    total: 1,
    loadingMore: false,
    cap: null,
    capFailed: false,
    matches: [],
    outcome: null,
    setOutcome: () => {},
    failure: null,
    failureDetail: null,
    failureFrom: null,
    busy: false,
    reload: () => {},
    loadMore: () => {},
    findOrders: async () => {},
    clearMatches: () => {},
    attach: async () => true,
    attaching: null,
    openAttach: () => {},
    closeAttach: () => {},
    dismissing: null,
    openDismiss: () => {},
    closeDismiss: () => {},
    dismiss: async () => true,
    restore: async () => true,
    refundPaid: async () => true,
    withdrawals: [],
    withdrawalsFailed: false,
    withdrawalsView: 'waiting' as const,
    setWithdrawalsView: () => {},
    withdrawalsHistory: [],
    withdrawalsHistoryFailed: false,
    withdrawalsHistoryLoading: false,
    withdrawalsHistoryTotal: null,
    markWithdrawalSent: async () => true,
    cancelWithdrawal: async () => true,
    sends: [],
    sendsFailed: false,
    retrySend: async () => true,
    ...over,
  } as State;
}

const view = (over: Partial<State> = {}, locale: 'en' | 'ar' = 'en') =>
  renderScreen(createElement(WalletView, { state: state(over) }), locale);

test('a refund still owed says since when, and carries the one action that clears it', () => {
  const owed = message({ outcome: 'refund', status: 'matched', refundOwedAt: at, refundClaimId: 'c1' });
  const text = view({ rows: [owed] });
  assert.match(text, /Refund owed/);
  assert.match(text, /Owed since/);
  assert.match(text, /Mark refund paid/);
  assert.match(view({ rows: [owed] }, 'ar'), /علّم إن المبلغ اترد/);
});

test('a refund that was handed back says so with the date, and offers no second hand-back', () => {
  const paid = message({ outcome: 'refund', status: 'matched', refundOwedAt: at, refundedAt: at });
  const text = view({ rows: [paid] });
  assert.match(text, /Refund paid/);
  assert.match(text, /Paid into his balance on/);
  assert.doesNotMatch(text, /Mark refund paid/);
  assert.match(view({ rows: [paid] }, 'ar'), /رجع على رصيده في/);
});

test('the refund state is the row the server sent, and only a refund row is owed', () => {
  const [owed] = parseLedgerPage({
    rows: [{ ...message(), outcome: 'refund', refundOwedAt: at, refundedAt: null, refundClaimId: 'c1' }],
    total: 1,
  }).rows;
  assert.equal(owed.refundOwedAt, at);
  assert.equal(owed.refundClaimId, 'c1');
  assert.equal(refundStillOwed(owed), true);
  // the same money, once it has been handed back
  const [paid] = parseLedgerPage({
    rows: [{ ...message(), outcome: 'refund', refundOwedAt: at, refundedAt: at }],
    total: 1,
  }).rows;
  assert.equal(refundStillOwed(paid), false);
  // and a message that is not a refund at all is never owed
  assert.equal(refundStillOwed(message({ outcome: 'waiting' })), false);
});

test('a refund somebody already cleared gets its own sentence, not "unknown"', () => {
  assert.equal(walletRefusalFor({ message: 'nothing is owed on this claim' }).key, 'nothingOwed');
  assert.equal(walletRefusalFor({ message: 'nothing is owed on this message' }).key, 'nothingOwed');
  assert.match(enWallet['admin.wallet.failure.nothingOwed'], /already handed back/);
  assert.match(arWallet['admin.wallet.failure.nothingOwed'], /مفيش حاجة مستحقة/);
});

test('a refund an admin cleared by hand says what he wrote, not where the money went', () => {
  const cleared = message({
    outcome: 'refund',
    status: 'matched',
    refundOwedAt: at,
    refundedAt: at,
    refundNote: 'handed to him in cash at the shop',
  });
  const text = view({ rows: [cleared] });
  assert.match(text, /handed to him in cash at the shop/);
  assert.match(text, /Paid back on/);
  assert.doesNotMatch(text, /Paid into his balance/);
  // the automatic credit has no note, and keeps the sentence that is true of it
  const credited = message({ outcome: 'refund', refundOwedAt: at, refundedAt: at });
  assert.match(view({ rows: [credited] }), /Paid into his balance on/);
  assert.match(view({ rows: [cleared] }, 'ar'), /اترد في/);
});

test('the refund filter is named for the money, not for one of its two states', () => {
  const text = view();
  assert.match(text, /Refunds/);
  assert.match(view({}, 'ar'), /استردادات/);
  // the row itself still says which of the two it is
  assert.match(view({ rows: [message({ outcome: 'refund', refundOwedAt: at })] }), /Refund owed/);
});
