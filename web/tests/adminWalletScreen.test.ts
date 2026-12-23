// The wallet screen's own level: what an admin reads on it, in both languages.
// The server decides the facts; this file holds the screen to saying them - a
// failed limits read that cannot be mistaken for "no limit", a ledger that says
// how much it is not showing, a dismissal that names the money, and a
// confirmation that gave up with a way to send it again.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import './harness/register.mjs';

const { renderScreen } = await import('./harness/render.ts');
const { createElement } = await import('react');
const { WalletView } = await import(
  '../src/features/admin-wallet/presentation/components/WalletView.tsx'
);
const { parseLedgerPage, parseConfirmationTexts, walletFailureFor, walletRefusalFor } = await import(
  '../src/features/admin-wallet/domain/wallet.ts'
);
const { arWallet } = await import('../src/i18n/ar-wallet.ts');
const { enWallet } = await import('../src/i18n/en-wallet.ts');

const at = '2026-12-21T13:34:10+02:00';

/** One confirmation text that gave up, for the section that lists them. */
const send = {
  id: 's1',
  orderCode: 'MK-000123',
  phone: '01000025102',
  amountPiasters: 750,
  attempts: 3,
  lastError: 'the gateway answered 500',
  createdAt: at,
  state: 'failed',
  deliveryState: 'failed' as const,
  deliveredAt: null,
};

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
    outcome: 'waiting' as const,
    wallet: '01025846123',
    walletUnconfigured: false,
    simNumber: 1,
    recipientWallet: null,
    status: 'unmatched',
    matchKind: null,
    matchedOrderCode: null,
    refundOwedAt: null,
    refundedAt: null,
    refundClaimId: null,
    refundNote: null,
    ...over,
  };
}

type State = Parameters<typeof WalletView>[0]['state'];

function state(over: Partial<State> = {}): State {
  return {
    status: 'ready',
    rows: [],
    total: 0,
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

test('a limits read that failed says so, and never reads as "no limit"', () => {
  const text = view({ capFailed: true });
  assert.match(text, /not the same as no limit/);
  assert.match(text, /could not be read/);
  assert.doesNotMatch(text, /left today/);
  assert.match(view({ capFailed: true }, 'ar'), /مش معناه إن مفيش حد/);
});

test('the ledger says how much of it is on screen', () => {
  const text = view({ rows: [message()], total: 240 });
  assert.match(text, /1 of 240/);
  assert.match(view({ rows: [message()], total: 240 }, 'ar'), /1 من 240/);
});

test('the next page is offered only while there is one', () => {
  assert.match(view({ rows: [message()], total: 240 }), /Show the next page/);
  assert.doesNotMatch(view({ rows: [message()], total: 1 }), /Show the next page/);
});

test('a dismissed message can be put back in the queue', () => {
  const text = view({ rows: [message({ outcome: 'dismissed' })] });
  assert.match(text, /Put back in the queue/);
  assert.match(view({ rows: [message({ outcome: 'dismissed' })] }, 'ar'), /رجّعها للطابور/);
});

test('the dismissal confirmation names the amount and who sent it', () => {
  const text = view({ dismissing: message() });
  assert.match(text, /7\.50 EGP/);
  assert.match(text, /01010073990/);
  assert.match(text, /027097061332/);
  assert.match(text, /no order has it/);
});

test('the attach sheet offers the orders for the amount, not a search box with nothing in it', () => {
  const text = view({
    attaching: message(),
    matches: [{ id: 'o1', code: 'MK-000123', totalPiasters: 750, status: 'placed' }],
  });
  assert.match(text, /MK-000123/);
  assert.match(text, /nearest in time first/);
});

test('when no order is for the amount, the sheet says which amount', () => {
  const text = view({ attaching: message(), matches: [] });
  assert.match(text, /No open order is for 7\.50 EGP/);
});

test('a message the parser could not read asks what the transfer was for', () => {
  const text = view({ attaching: message({ amountPiasters: null, reference: null }), matches: [] });
  assert.match(text, /What was the transfer for\?/);
  assert.match(text, /Say what the transfer was for/);
  assert.match(
    view({ attaching: message({ amountPiasters: null, reference: null }), matches: [] }, 'ar'),
    /التحويل كان بمبلغ كام/,
  );
});

test('a confirmation that gave up is on the screen with a way to send it again', () => {
  const text = view({ sends: [send] });
  assert.match(text, /Confirmation texts/);
  assert.match(text, /the gateway answered 500/);
  assert.match(text, /Not delivered/);
  assert.match(text, /Send again/);
  assert.match(view({ sends: [send] }, 'ar'), /ابعت تاني/);
  assert.match(view({ sends: [send] }, 'ar'), /متوصلتش/);
});

test('a delivered text is quiet, and offers nothing to do', () => {
  const delivered = {
    ...send,
    state: 'sent',
    deliveryState: 'delivered' as const,
    deliveredAt: at,
  };
  const text = view({ sends: [delivered] });
  assert.match(text, /Delivered/);
  assert.doesNotMatch(text, /Send again/);
  assert.doesNotMatch(text, /Not delivered/);
  assert.match(view({ sends: [delivered] }, 'ar'), /وصلت/);
});

test('a text with no report says it is not confirmed, rather than delivered or failed', () => {
  const unconfirmed = { ...send, state: 'sent', deliveryState: 'unconfirmed' as const };
  const text = view({ sends: [unconfirmed] });
  assert.match(text, /Sent, not confirmed/);
  assert.doesNotMatch(text, /Delivered/);
  assert.doesNotMatch(text, /Send again/);
  assert.match(view({ sends: [unconfirmed] }, 'ar'), /اتبعتت ومش متأكدين/);
});

test('a text that was tried again reads queued, not the failure it replaced', () => {
  // the retry clears the delivery state (0278), so the row is back in the
  // outbox: queued, with nothing to press until a report says otherwise
  const retried = { ...send, state: 'pending', deliveryState: 'queued' as const, deliveredAt: null };
  const text = view({ sends: [retried] });
  assert.match(text, /Queued/);
  assert.doesNotMatch(text, /Not delivered/);
  assert.doesNotMatch(text, /Send again/);
  assert.match(view({ sends: [retried] }, 'ar'), /في الطابور/);
});

test('nothing to send draws no section at all', () => {
  assert.doesNotMatch(view({ sends: [] }), /Confirmation texts/);
});

test('the page carries the total the server counted, and a missing one is not invented', () => {
  assert.deepEqual(
    parseLedgerPage({ rows: [], total: 240 }).total,
    240,
    'the total the server sent is the one the screen says',
  );
  assert.equal(parseLedgerPage({ rows: [{ id: 'm1', rawText: 'x' }] }).total, 1);
  assert.equal(parseLedgerPage(null).total, 0);
});

test('a send row the server sent badly is dropped, not shown half empty', () => {
  const sends = parseConfirmationTexts([
    { id: 's1', order_code: 'MK-1', phone: '0100', amount_piasters: 750, attempts: 3, last_error: 'x', created_at: at, state: 'sent' },
    { order_code: 'MK-2' },
    null,
  ]);
  assert.equal(sends.length, 1);
  assert.equal(sends[0].attempts, 3);
  assert.deepEqual(parseConfirmationTexts({ rows: [] }), []);
});

test('a text with no delivery report is not delivered: it is sent and unconfirmed', () => {
  const [row] = parseConfirmationTexts([{ id: 's1', state: 'sent' }]);
  assert.equal(row.deliveryState, 'unconfirmed');
  assert.equal(row.deliveredAt, null);
  // the outbox still holding it is queued, not unconfirmed
  assert.equal(parseConfirmationTexts([{ id: 's1', state: 'pending' }])[0].deliveryState, 'queued');
  // and an outbox that gave up is failed, report or no report
  assert.equal(parseConfirmationTexts([{ id: 's1', state: 'failed' }])[0].deliveryState, 'failed');
});

test('the delivery report is what can say delivered, and it carries the time', () => {
  const [row] = parseConfirmationTexts([{ id: 's1', state: 'sent' }], { s1: { state: 'delivered', at } });
  assert.equal(row.deliveryState, 'delivered');
  assert.equal(row.deliveredAt, at);
  // a state the screen does not know is not invented: it falls back to the outbox
  const [odd] = parseConfirmationTexts([{ id: 's2', state: 'sent' }], {
    s2: { state: 'teleported', at: null },
  });
  assert.equal(odd.deliveryState, 'unconfirmed');
});

test('a transfer that was paid back is not reported as an order that is already paid', () => {
  // the server's sentence, with the date it names
  const refusal = walletRefusalFor({
    message:
      'this transfer was already paid back to the customer on 21 Dec 2026, so it cannot pay an order',
  });
  assert.equal(refusal.key, 'paidBack');
  assert.equal(refusal.detail, '21 Dec 2026');
  // the general phrase sits inside the specific one: the specific one wins
  assert.notEqual(
    walletRefusalFor({ message: 'this transfer was already paid back to the customer' }).key,
    'orderPaid',
  );
  assert.equal(walletFailureFor({ message: 'this order is already paid' }), 'orderPaid');
});

test('a refusal that names no date still reads as a refund, without a blank', () => {
  const refusal = walletRefusalFor({ message: 'this transfer was already paid back to the customer' });
  assert.equal(refusal.key, 'paidBack');
  assert.equal(refusal.detail, null);
});

test('the other refusals the attach path can produce have their own arms', () => {
  assert.equal(walletFailureFor({ message: 'this order has already been settled' }), 'settled');
  assert.equal(
    walletFailureFor({
      message: 'this order was cancelled: this payment is a refund to arrange, not a payment for it',
    }),
    'orderCancelled',
  );
  assert.equal(
    walletFailureFor({ message: 'this message is for 750 piasters and the order is 900' }),
    'amountDiffers',
  );
});

test('the screen shows the refusal with the date in it', () => {
  const text = view({
    rows: [],
    failure: 'paidBack',
    failureDetail: '21 Dec 2026',
    failureFrom: 'attach',
  });
  assert.match(text, /paid back to the customer’s balance on 21 Dec 2026/);
  assert.match(text, /cannot pay an order/);
  const arabic = view(
    { rows: [], failure: 'paidBack', failureDetail: '21 Dec 2026', failureFrom: 'attach' },
    'ar',
  );
  assert.match(arabic, /21 Dec 2026/);
  assert.match(arabic, /مينفعش يدفع طلب/);
});

test('a paid-back refusal with no date does not print an empty hole', () => {
  const text = view({ rows: [], failure: 'paidBack', failureDetail: null, failureFrom: 'attach' });
  assert.match(text, /paid back to the customer’s balance, so it cannot pay an order/);
  assert.doesNotMatch(text, /on ,/);
});

test('the new refusals read as their own sentences, not as a generic failure', () => {
  assert.equal(walletFailureFor({ message: 'this message is not dismissed' }), 'notDismissed');
  assert.equal(walletFailureFor({ message: 'this send has no phone number on the order' }), 'noPhone');
  assert.equal(walletFailureFor({ message: 'this message has no amount the parser could read' }), 'noAmount');
  for (const failure of [
    'notDismissed',
    'noPhone',
    'noAmount',
    'paidBack',
    'paidBackNoDate',
    'settled',
    'orderCancelled',
    'amountDiffers',
  ]) {
    assert.ok(enWallet[`admin.wallet.failure.${failure}`], `en ${failure}`);
    assert.ok(arWallet[`admin.wallet.failure.${failure}`], `ar ${failure}`);
  }
});

test('the two dictionaries still carry the same keys', () => {
  assert.deepEqual(Object.keys(enWallet).sort(), Object.keys(arWallet).sort());
});
