# How long the customer waits for the "your money arrived" SMS

One message goes out when a Vodafone Cash payment is confirmed: the order is
paid, and the customer is told so (`supabase/functions/wallet-sms`). This is the
path it takes, and the bound on each step.

## The path

1. The wallet texts Ali's phone, the phone posts the message to `wallet-webhook`,
   and the matcher confirms the claim. That is one database transaction.
2. `queue_wallet_payment_sms()` writes the outbox row and posts it to the
   function in the same transaction (0276).
3. The function claims the row, sends it through the gateway, and writes back
   what it sent.
4. The phone sends the SMS.

## The bound

**A minute, plus up to fifteen minutes of retries.** The steps are:

| step | bound | where |
| --- | --- | --- |
| the row is written and posted | immediate, same transaction | `queue_wallet_payment_sms()` (0276) |
| the sweep retries a row that is still pending | every 60 seconds | `sweep_wallet_payment_sms()`, pg_cron `wallet-payment-sms` (0244) |
| a row a call claimed and never answered for | 5 minutes, then back in the queue | the same sweep |
| attempts before the sweep gives up | 3 | the same sweep |

So the normal case is seconds: the post leaves with the transaction, the function
answers, the phone sends. The worst case for a text that is going to arrive at
all is the sweep's three attempts, and the sweep only runs once a minute, so the
figure to plan against is **60 seconds plus up to 15 minutes** of retry, not a
few seconds.

## The one caveat, and why the sweep stays

The post can fire before the transaction commits. When it does, the function
reads nothing, answers `skipped`, and the row is still `pending` - so the next
sweep posts it and the message goes out a minute later. The failure mode
degrades to the old behaviour; it never loses a text. Calling the function twice
is safe by construction: its claim is a conditional update (`pending` →
`sending`), so only the caller that wins it sends, and a duplicate POST carries
the same gateway id, which the gateway answers `409` - the same message already
there, which the function records as sent.

## What "sent" means, and what it does not

`sent` on the row means the gateway accepted the job. It never meant the phone
sent it, and before 0277 there was no way to tell the difference: a message the
app refused to send (no `simNumber`, no credit, a dead SIM) was recorded as sent
and the customer received nothing.

Now the phone's own reports are stored (`wallet_payment_sms_events`) and the send
row carries `delivery_state` and `delivered_at`. A send whose `delivery_state` is
still null is a message the phone never reported on, which is where a message
that never left the handset sits.
