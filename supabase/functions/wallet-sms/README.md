# wallet-sms

Sends the one message a customer gets when their Vodafone Cash payment lands: their money arrived
and their order is paid. Nothing is sent to the shops in this flow.

The database queues the row (migrations 0244 and 0276) the moment a payment is confirmed, with the
claim id unique in the table, and `queue_wallet_payment_sms()` posts it to this function inside the
same transaction, so the message leaves at once instead of on the next tick. The sweep
(`sweep_wallet_payment_sms()`, every minute) is the retry: a post that fired before the transaction
committed, a call that never came back, and a gateway failure all end up there. The recipient is the
order's own phone (`orders.address_phone`, falling back to the account phone), and the SIM is the
one the money arrived on (`wallet_payment_sms.sim_number`, 1 when the row has none) because the app
refuses a send without one. The bounds are in `docs/latency.md`.

The phone's `sms:sent`, `sms:delivered` and `sms:failed` events are stored by `wallet-webhook`
(migration 0277) and move `delivery_state` on the row, so "sent" here - the gateway accepted the job

- is no longer the only thing we know.

## Why a retry cannot text twice

The row's `state` is the lock: the function claims `pending → sending` with a conditional update,
and a caller that loses the race answers `skipped`. A row that was claimed by a call that never came
back is returned to `pending` by the sweep after five minutes, while it still has attempts left. The
gateway is also given our own message id (`wallet-<row>`), so even a duplicated POST is the same
message on its side.

## The wording is code, not a setting

`PAID_SMS` in `gateway.ts` is the sentence. `setting_rules` has no text kind and 0061 says not to
widen it, so changing this wording is a code change and a deploy, not a dashboard edit. The text
actually sent is written back onto the row, so the record is the words and not a template that has
moved on.

## Configuration

| Name                                           | Where                     | Value                                 |
| ---------------------------------------------- | ------------------------- | ------------------------------------- |
| `SMS_GATEWAY_URL`                              | function secret           | `https://api.sms-gate.app`            |
| `SMS_GATEWAY_USERNAME`, `SMS_GATEWAY_PASSWORD` | function secrets          | the credentials on the app's Home tab |
| `SMS_GATEWAY_DEVICE_ID`                        | function secret, optional | pins the send to one phone            |
| `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`    | set by Supabase           | nothing to do                         |

The deploy workflow sets `wallet_sms_function_url` in `settings`, which is where the sweep reads the
address.

## Tests

`deno test` in this folder: the text, the money formatting, the stable gateway id, the claim (so a
second call skips), and a refused send recorded as failed rather than sent.
