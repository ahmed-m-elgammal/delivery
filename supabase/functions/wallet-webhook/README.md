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
