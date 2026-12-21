# Wallet payments: the server contract the checkout screen calls

The phone is the terminal. A customer pays Ali's Vodafone Cash wallet, the wallet
texts Ali's Android phone, android-sms-gateway posts that SMS to
`wallet-webhook`, and the transaction code the customer types at checkout is
matched against the messages we already hold. There is no merchant account, no
settlement file and no callback from the wallet.

This document is the contract for the customer screen. It is written so the
screen can be built without reading the SQL. Everything below is implemented and
tested server-side (migrations 0237 to 0244).

## What the screen does, in Ali's order

1. The customer picks Vodafone Cash at checkout. The order id and the price
   already exist by then.
2. The screen shows the USSD string to dial, as readable text. It does not dial.
3. After that, one input: the transaction code (رقم العملية) from the message
   the customer receives. That is the only thing they type.
4. The screen calls `submit_wallet_payment(order id, code, price)`.
5. On `paid`, the order is paid.

## The USSD string

Two settings hold it:

| key | default | meaning |
| --- | --- | --- |
| `wallet_payment_number` | `01025846123` | the wallet number the customer pays |
| `wallet_payment_ussd_template` | `*9*7*{price}*{number}#` | `{price}` is the order total in EGP, `{number}` the wallet number |

`{price}` is the order total in EGP as the customer sees it: 500 piasters
renders `5`, 507 renders `5.07` (the same rule as `egp()` in
`supabase/functions/wallet-sms/gateway.ts`).

The server does the substitution: `submit_wallet_payment` answers `ussd` in its
`waiting` reply, built by `wallet_ussd_string()` from the two settings and the
order's own total. The screen shows that string as text the customer can read
and dial; it never builds the string itself, so the number and the shape of the
string are changed in one place, by Ali, and not in a release.

## The one call: `submit_wallet_payment(p_order_id uuid, p_code text, p_price bigint)`

`p_price` is the order total in **piasters**, the number the screen already shows
as EGP. The server compares it to the order's own total and never trusts it.

Every answer is a JSON object with `status`. The screen renders these seven
states and nothing else:

| `status` | when | extra fields | what the screen shows |
| --- | --- | --- | --- |
| `paid` | the code is this order's payment | `orderId`, `kind` (`reference` or `manual`) | paid: stop asking, the order moves on |
| `waiting` | no message with that code has arrived yet | `orderId`, `expiresAt`, `ussd` | "still checking", with the deadline and the USSD string to show |
| `used` | that code already paid another order, or an admin dismissed it, and the money is not in a balance | `orderId` | that code is not usable for this order |
| `refunded` | that code's money was paid back and is now in the customer's balance (a cancelled order, or a transfer no order could take) | `orderId` | "This transfer was paid back to your balance" - the money did not vanish, it is in the balance he can spend or send to his wallet |
| `mismatch` | the code is ours but its amount is not this order's total, or `p_price` was not the order total | `orderId`, `expectedPiasters` | the amount does not match this order |
| `queued` | a message arrived and a person has to look at it (the balance did not chain, or two orders claim the same code) | `orderId`, `why` | "we are checking it", do not promise paid |
| `expired` | the wait ran out and the order was cancelled, or the order was already cancelled | `orderId` | the order is cancelled, pay again means a new order |

Errors (a JSON error from PostgREST, not a `status`):

| code | message | meaning |
| --- | --- | --- |
| `22023` | `that is not a transaction code` | not 6 to 20 digits after stripping spaces and dashes |
| `42501` | `not your order` | the caller is not the order's customer and not an admin |
| `P0002` | `order not found` | no such order |

An order that is already paid answers `paid` on the first call, so the screen
does not need a separate "is it paid" query.

## Re-checking

`submit_wallet_payment` is idempotent and is both the submit and the poll. Call
it when the customer taps submit, then again on a timer for about two minutes
(the SMS lags the transfer). Suggested cadence: immediately, then every 4
seconds for 60 seconds, then every 10 seconds for another 60, then stop and leave
the `waiting` state with its `expiresAt` on screen.

The deadline is set by the first call and is never extended by a re-check, so a
screen that polls for ten minutes cannot hold an order open past the wait Ali
set (`wallet_payment_wait_min`, default 15 minutes). When it runs out, the sweep
(0243) cancels the order the same way a customer cancellation is recorded, and
the next call answers `expired`.

## What the order does while it waits

- The price is locked: `orders.total_payable` cannot change while the claim is
  waiting, whoever tries.
- Nobody moves the order on: the vendor cannot accept it, no status step can be
  written for any of its parts, while the claim is waiting.
- The vendor still sees the order on their board; it simply cannot be accepted
  until the money is proven.

## The fallback path (a customer who cannot find their code)

`declare_wallet_payment(p_order_id uuid, p_reference text, p_payer_wallet text)`
records a claim with the wallet the customer is paying from, and the matcher
then accepts a message from that wallet, for that exact amount, within twenty
minutes of the order. This is the secondary path, not the primary: it is
ambiguous by construction (two orders of the same value from one wallet inside
the window go to the admin queue, never to a guess). The screen Ali described
does not use it; it exists for the customer who cannot find رقم العملية.

## The admin queue

The unmatched messages are listed by `admin_wallet_inbound('unmatched', 100)`:
raw text, parsed fields, `chain` (`ok` / `broken` / `unknown`), and why the row
is still there. An admin attaches one to an order with
`admin_attach_wallet_message(message id, order id)` (order lookup reuses
`admin_orders_search`) or dismisses it with
`admin_dismiss_wallet_message(message id, reason)`. A matched message can never
be attached to a second order, and an order can never be paid twice.

## What is not built

- The Flutter checkout screen itself (payment method row, USSD text, code input,
  the poll). There is no Flutter toolchain in the environment this was built in,
  the ARB files and generated localizations are CI-checked, and every screen PR
  in this repo needs a rendered screenshot in both languages. The contract above
  is what the screen calls.
- `orders.payment_method` still accepts only `cash`, and `place_order` takes no
  payment method, so the order a wallet customer places is created the same way
  it is today; the wallet side of it is the claim. Opening the method is a
  product decision for Ali, and it belongs in the same PR as the screen.
