# wallet-webhook

Receives the phone's incoming SMS from android-sms-gateway (cloud mode), verifies the gateway's
HMAC, stores the message with its parsed fields, and asks the database whether it pays an order.

The phone is the wallet terminal: a customer pays a Vodafone Cash wallet, the wallet texts the
shop's phone, and that text is the only proof the money arrived. Cloud mode is required because
Supabase cannot reach a phone on a shop network.

## What it does, in order

1. `POST` only. Anything else is 405.
2. Read the raw body as text, once. The signature covers the raw bytes followed by `X-Timestamp`, so
   the body must not be re-serialised before verifying.
3. Verify with `WALLET_WEBHOOK_SECRET`: unsigned, missing timestamp, a timestamp more than five
   minutes off, or a wrong signature is refused (401, 408 for stale). A retry re-signs with a fresh
   timestamp, so the short window costs nothing and a captured body cannot be replayed tomorrow.
4. Keep only `sms:received` and `sms:batch:received`. A ping or a delivery receipt is answered 200
   with `{"stored":0}` so the phone stops retrying.
5. Insert with ignore-duplicates on `(deviceId, messageId)`. The envelope is reused verbatim across
   the gateway's 14 retries over about two days, and message ids are only unique per device, so that
   pair is the identity.
6. Ask `match_wallet_message` for each newly stored row. A matching failure is reported, never
   thrown: the message is already accepted, and the row is in the admin queue either way.

## Two templates, not one translated

The wallet sends Arabic and English messages with the same facts laid out differently. The parser
detects which template a message is and runs that template's reader; the two share the field helpers
(digits, piastres, the canonical `01xxxxxxxxx` payer number, the Cairo clock) so a payer number from
an English message and one from an Arabic message compare equal.

- Arabic (Ali's 21 Dec 2026 sample): `رقم العملية`, a `yy-mm-dd` date, and both wallets written out.
- English (his 26 May 2026 sample): a month-name date with a 12-hour clock, `EGP300` as a prefix,
  the sender with a `00` international prefix, a `Ref:` label, and `to Mobile Account Number 9865`,
  which is an account number and NOT the receiving wallet. That field is stored as null rather than
  guessed.

The English reader exists because Vodafone sometimes sends its own messages in English (Ali, at the
start). The sample above arrived by InstaPay into his own wallet, and InstaPay is out of scope as a
payment route; it is simply the only English message we have to write the reader against. Which
reader read a row is stored on it (`parse_template`), so a message nobody could read is visible as
such in the queue.

That sample cannot auto-match, and the reason is worth writing down because it is the whole
mechanism: on the InstaPay receipt the reference the payer sees is `155823804754`, while the
Vodafone SMS says the transaction number is `027104798260`. In wallet to wallet those two numbers
are identical - the customer types what their own SMS shows, and the merchant's SMS carries the same
number. An InstaPay-funded message therefore arrives, matches nothing, and lands in the queue for a
person, which is the right place for it.

What an auto-matchable English message would need: the same transaction number the payer can read in
their own confirmation, a labelled field carrying it (the Arabic message's `رقم العملية` has an
English counterpart), the amount as an integer of piastres, and the receiving wallet named in full
rather than as the four-digit `Mobile Account Number` this sample shows. Until a real
Vodafone-to-Vodafone English message is in hand, the reader stays a safety net: it reads what it can
and the row queues.

Anything matching neither reader is `unparsed`: it keeps its raw text, the sender, the received
time, the device id and the message id, and it goes to the admin queue. It is never treated as a
non-payment and never dropped, because an unread English payment silently ignored means the
customer's money arrived and their order sits unpaid with no record of why.

## Configuration

| Name                                        | Where           | Value                                                           |
| ------------------------------------------- | --------------- | --------------------------------------------------------------- |
| `WALLET_WEBHOOK_SECRET`                     | function secret | the signing key from the app: Settings → Webhooks → Signing Key |
| `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY` | set by Supabase | nothing to do                                                   |

Register the webhook on the device with the gateway's own API:

    curl -X POST -u <username>:<password> -H 'Content-Type: application/json' \
      -d '{"url":"https://<project-ref>.supabase.co/functions/v1/wallet-webhook","event":"sms:received"}' \
      https://api.sms-gate.app/3rdparty/v1/webhooks

Turn RCS off in Google Messages and turn battery optimisation off for the app, or SMS webhooks never
fire at all.

## Tests

`deno test` in this folder. The parser is tested against Ali's two real samples (21 Dec 2026) plus a
decimal amount, Arabic-Indic digits, a message with no balance line, one with a balance but no
transaction number, and one with no amount. The signature, the envelope shapes and the
no-double-match rule are covered without touching the network.
