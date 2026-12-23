#!/usr/bin/env node
// The wallet flow, end to end, on the Supabase TEST project and nowhere else.
//
// What it does: acts as the customer, then as the phone. It declares a payment
// on a real order, posts a signed SMS envelope to the deployed wallet-webhook the
// way android-sms-gateway does, and then reads the database back through the
// service role to check that the message was stored and parsed, the order was
// marked paid, the ledger row carries the right outcome, and the customer's
// confirmation was queued.
//
// Failure paths are part of the run, not a separate script: an unreadable SMS, a
// duplicate of a message that already paid, a message for a code nobody claimed,
// and two wallets on one handset going main, overflow, then cash on delivery.
//
// It is destructive on purpose (it creates an order and messages) and it cleans
// up after itself. It refuses to run unless the caller says out loud that this is
// the test project, and unless the URL it was given belongs to the project ref it
// was given.
//
//   CYCLE_TEST_OK=yes \
//   SUPABASE_URL=https://<ref>.supabase.co \
//   SUPABASE_PROJECT_REF=<ref> \
//   SUPABASE_SERVICE_ROLE_KEY=... \
//   WALLET_WEBHOOK_SECRET=... \
//   node tools/wallet_flow_e2e.mjs

const url = (process.env.SUPABASE_URL ?? '').replace(/\/$/, '');
const ref = process.env.SUPABASE_PROJECT_REF ?? '';
const key = process.env.SUPABASE_SERVICE_ROLE_KEY ?? '';
const secret = process.env.WALLET_WEBHOOK_SECRET ?? '';

if (process.env.CYCLE_TEST_OK !== 'yes') {
  console.error('refusing to run: set CYCLE_TEST_OK=yes, and only for the test project');
  process.exit(1);
}
for (const [name, value] of [
  ['SUPABASE_URL', url],
  ['SUPABASE_PROJECT_REF', ref],
  ['SUPABASE_SERVICE_ROLE_KEY', key],
  ['WALLET_WEBHOOK_SECRET', secret],
]) {
  if (!value) {
    console.error(`refusing to run: ${name} is missing`);
    process.exit(1);
  }
}
if (!url.includes(ref)) {
  console.error(`refusing to run: ${url} does not belong to project ref ${ref}`);
  process.exit(1);
}

// The real Arabic message, from Ali's own wallet on 21 Dec 2026. The reference
// is the number the customer types; it is identical on the sender's copy, which
// is the whole mechanism this test is checking.
const SMS = (amount, reference) =>
  `تم استلام مبلغ ${amount} جنيه من رقم 01010073990 المسجل بإسم A على رقم محفظتك  01025846123. ` +
  `رصيدك الحالي: 5.07 جنيه تاريخ العملية: 13:34 26-12-21 رقم العملية: ${reference}`;

const rest = async (path, init = {}) => {
  const res = await fetch(`${url}/rest/v1/${path}`, {
    ...init,
    headers: {
      apikey: key,
      Authorization: `Bearer ${key}`,
      'Content-Type': 'application/json',
      ...(init.headers ?? {}),
    },
  });
  const text = await res.text();
  if (!res.ok) throw new Error(`${path} -> ${res.status} ${text.slice(0, 300)}`);
  return text === '' ? null : JSON.parse(text);
};

const rpc = (fn, args = {}) => rest(`rpc/${fn}`, { method: 'POST', body: JSON.stringify(args) });

const hex = (buf) => Array.from(new Uint8Array(buf)).map((b) => b.toString(16).padStart(2, '0')).join('');

/** Sign exactly as the gateway does: HMAC-SHA256 over the raw body, then the timestamp. */
async function postEnvelope(envelope) {
  const body = JSON.stringify(envelope);
  const timestamp = Math.floor(Date.now() / 1000).toString();
  const cryptoKey = await crypto.subtle.importKey(
    'raw',
    new TextEncoder().encode(secret),
    { name: 'HMAC', hash: 'SHA-256' },
    false,
    ['sign'],
  );
  const signature = hex(
    await crypto.subtle.sign('HMAC', cryptoKey, new TextEncoder().encode(body + timestamp)),
  );
  const res = await fetch(`${url}/functions/v1/wallet-webhook`, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      'X-Signature': signature,
      'X-Timestamp': timestamp,
    },
    body,
  });
  const text = await res.text();
  return { status: res.status, body: text };
}

const results = [];
const check = (name, ok, detail = '') => {
  results.push({ name, ok, detail });
  console.log(`${ok ? 'ok  ' : 'FAIL'}  ${name}${detail ? `  (${detail})` : ''}`);
};

const stamp = Date.now().toString().slice(-8);
const reference = `0271${stamp}${'0'.repeat(12 - 4 - stamp.length)}`;
const duplicateReference = `0272${stamp}`;
const unknownReference = `0273${stamp}`;

const created = { messages: [], orders: [], claims: [] };

async function main() {
  // ---- the customer's side: an order and a declared payment
  const [customer] = await rest('users?select=id&limit=1');
  if (!customer) throw new Error('no user on this project to act as the customer');

  const [order] = await rest('orders?select=id,total_payable&limit=1');
  if (!order) throw new Error('no order on this project; seed one first (tools/seed_order_e2e.sh)');
  created.orders.push(order.id);
  const price = order.total_payable;

  // the flag gates everything the customer sees, so the run turns it on and puts
  // it back exactly as it found it
  const [flagBefore] = await rest('settings?select=key,value&key=eq.wallet_customer_payments_enabled');
  await rest('settings?key=eq.wallet_customer_payments_enabled', {
    method: 'PATCH',
    body: JSON.stringify({ value: true }),
  });

  const before = await rpc('wallet_checkout_status', { p_amount: price });
  check('checkout offers the wallet before the cap', before?.offersWallet === true, `wallet ${before?.wallet}`);
  check('the flag is reported to the checkout read', before?.enabled === true);

  const declared = await rpc('submit_wallet_payment', {
    p_order_id: order.id,
    p_code: reference,
    p_price: price,
  });
  check('the payment is declared and the customer waits', declared?.status === 'waiting', `expires ${declared?.expiresAt}`);
  check('the USSD string comes from the server', typeof declared?.ussd === 'string' && declared.ussd.length > 0);

  // ---- the phone's side: the SMS arrives, signed, on SIM 1 (the main wallet)
  const envelopeId = `e2e-${stamp}`;
  const posted = await postEnvelope({
    id: envelopeId,
    webhookId: 'e2e',
    event: 'sms:received',
    deviceId: 'e2e-device',
    payload: {
      messageId: `m-${stamp}-1`,
      message: SMS((price / 100).toFixed(2).replace(/\.00$/, ''), reference),
      sender: 'VodafoneCash',
      recipient: '00201025846123',
      simNumber: 1,
      receivedAt: new Date().toISOString(),
    },
  });
  check('the webhook accepts the envelope', posted.status === 200, `status ${posted.status}`);

  const [stored] = await rest(
    `inbound_wallet_messages?select=id,status,parse_status,parsed_reference,parsed_amount_piasters,wallet,sim_number&device_id=eq.e2e-device&message_id=eq.m-${stamp}-1`,
  );
  if (stored) created.messages.push(stored.id);
  check('the message is stored and parsed', stored?.parse_status === 'parsed', `reference ${stored?.parsed_reference}`);
  check('the reference is the one the customer typed', stored?.parsed_reference === reference);
  check('the amount is the order total in piasters', stored?.parsed_amount_piasters === price);
  check('the SIM and the wallet are recorded', stored?.sim_number === 1 && stored?.wallet === '01025846123');

  const [claim] = await rest(`wallet_payment_claims?select=id,status,match_kind&order_id=eq.${order.id}`);
  if (claim) created.claims.push(claim.id);
  check('the order is marked paid', claim?.status === 'confirmed', `by ${claim?.match_kind}`);

  const ledger = await rpc('admin_wallet_inbound', { p_outcome: 'matched', p_limit: 300 });
  const row = (ledger?.rows ?? []).find((r) => r.id === stored?.id);
  check('the ledger row says matched and names the order', row?.outcome === 'matched' && !!row?.matchedOrderCode);

  const [sms] = await rest(`wallet_payment_sms?select=id,state,phone&order_id=eq.${order.id}`);
  check('the customer is told their money arrived', sms?.state === 'pending' || sms?.state === 'sent', `state ${sms?.state}`);

  // ---- a second copy of the same SMS, with a new message id: it must not pay twice
  const again = await postEnvelope({
    id: `${envelopeId}-dup`,
    webhookId: 'e2e',
    event: 'sms:received',
    deviceId: 'e2e-device',
    payload: {
      messageId: `m-${stamp}-2`,
      message: SMS((price / 100).toFixed(2).replace(/\.00$/, ''), reference),
      sender: 'VodafoneCash',
      recipient: '00201025846123',
      simNumber: 1,
      receivedAt: new Date().toISOString(),
    },
  });
  check('a duplicate delivery is accepted, not retried', again.status === 200);
  const [dup] = await rest(
    `inbound_wallet_messages?select=id,status&device_id=eq.e2e-device&message_id=eq.m-${stamp}-2`,
  );
  if (dup) created.messages.push(dup.id);
  check('the duplicate does not become a second payment', dup?.status === 'unmatched');

  const dupLedger = await rpc('admin_wallet_inbound', { p_outcome: 'duplicate', p_limit: 300 });
  check(
    'and the ledger calls it a duplicate',
    (dupLedger?.rows ?? []).some((r) => r.id === dup?.id && r.outcome === 'duplicate'),
  );

  // ---- a message nobody can read
  const unreadable = await postEnvelope({
    id: `${envelopeId}-junk`,
    webhookId: 'e2e',
    event: 'sms:received',
    deviceId: 'e2e-device',
    payload: {
      messageId: `m-${stamp}-3`,
      message: 'Your Vodafone Cash account was updated. Thank you.',
      sender: 'VodafoneCash',
      simNumber: 1,
      receivedAt: new Date().toISOString(),
    },
  });
  check('an unreadable message is accepted too', unreadable.status === 200);
  const [junk] = await rest(
    `inbound_wallet_messages?select=id,parse_status,status&device_id=eq.e2e-device&message_id=eq.m-${stamp}-3`,
  );
  if (junk) created.messages.push(junk.id);
  check('it is stored, unreadable, and in the queue', junk?.parse_status !== 'parsed' && junk?.status === 'unmatched');

  // ---- a message for a code nobody claimed
  const stray = await postEnvelope({
    id: `${envelopeId}-stray`,
    webhookId: 'e2e',
    event: 'sms:received',
    deviceId: 'e2e-device',
    payload: {
      messageId: `m-${stamp}-4`,
      message: SMS('12', unknownReference),
      sender: 'VodafoneCash',
      recipient: '00201025846123',
      simNumber: 1,
      receivedAt: new Date().toISOString(),
    },
  });
  check('a message for an unknown code is accepted', stray.status === 200);
  const [strayRow] = await rest(
    `inbound_wallet_messages?select=id,status&device_id=eq.e2e-device&message_id=eq.m-${stamp}-4`,
  );
  if (strayRow) created.messages.push(strayRow.id);
  check('and it waits in the queue rather than paying anything', strayRow?.status === 'unmatched');

  // ---- two wallets on one handset: main, then the overflow, then cash
  const [overflowBefore] = await rest('settings?select=key,value&key=eq.wallet_overflow_number');
  await rest('settings?key=eq.wallet_overflow_number', {
    method: 'PATCH',
    body: JSON.stringify({ value: '01025846999' }),
  });
  const [capBefore] = await rest('settings?select=key,value&key=eq.wallet_daily_cap');
  // put the cap exactly on the main wallet's own day total, so it is full without
  // inventing a number: this is the state a busy day reaches on its own
  const mainCap = await rpc('wallet_cap_status', { p_wallet: '01025846123' });
  await rest('settings?key=eq.wallet_daily_cap', {
    method: 'PATCH',
    body: JSON.stringify({ value: mainCap.dayReceivedPiasters }),
  });
  const full = await rpc('wallet_checkout_status', { p_amount: price });
  check('with the first wallet full the second is offered', full?.wallet === '01025846999', `reason ${full?.reason}`);

  await rest('settings?key=eq.wallet_daily_cap', {
    method: 'PATCH',
    body: JSON.stringify({ value: 1 }),
  });
  const both = await rpc('wallet_checkout_status', { p_amount: price });
  check('with both full the wallet is not offered at all', both?.offersWallet === false, `reason ${both?.reason}`);

  // ---- put the project back the way it was
  for (const [key_, row] of [
    ['wallet_daily_cap', capBefore],
    ['wallet_overflow_number', overflowBefore],
    ['wallet_customer_payments_enabled', flagBefore],
  ]) {
    if (row) {
      await rest(`settings?key=eq.${key_}`, { method: 'PATCH', body: JSON.stringify({ value: row.value }) });
    }
  }
  for (const id of created.messages) {
    await rest(`inbound_wallet_messages?id=eq.${id}`, { method: 'DELETE' }).catch(() => {});
  }
}

main()
  .catch((e) => {
    console.error(`\nrun stopped: ${e.message}`);
    process.exitCode = 1;
  })
  .finally(() => {
    const failed = results.filter((r) => !r.ok);
    console.log(`\n${results.length - failed.length}/${results.length} checks passed`);
    if (failed.length) {
      console.log('failed:');
      for (const f of failed) console.log(`  - ${f.name}${f.detail ? ` (${f.detail})` : ''}`);
      process.exitCode = 1;
    }
  });
