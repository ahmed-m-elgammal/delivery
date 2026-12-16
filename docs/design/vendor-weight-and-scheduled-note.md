# Design note: weight items and scheduled orders in the vendor dashboard

Status: **not built**. This is the shape the work would take, written so Ali can
say yes, no, or different before any migration number is spent on it. Nothing
here changes behavior today.

## 1. Weight items (spec: items sold by weight, AGREED 3 Dec 2026)

What is already in the database: `items.sold_by_weight`, `items.price_per_kg`,
`weight_options (item_id, grams)`, and `order_item_price_events (order_item_id,
final_grams, final_total, actor_id, at)`, which is append only. What is not
there is the vendor action that writes that event.

Two more things are missing, and together they are why this is more than one
vendor screen: the customer app drops every sold-by-weight item from the
catalog, and `place_order` refuses an order that carries one
(`place_order:weight_item_not_supported`). The path is unbuilt end to end, so a
confirm-weight button on its own would still sell nothing.

The spec is clear about the rules: the shop confirms the final weight, the price
is updated before delivery, the vendor's final weight and price stand with no
approval limit, the customer cannot veto a higher price, and the rider collects
the final amount (cash on delivery).

### The server side

One function, `vendor_finalize_weight(p_part_id uuid, p_lines jsonb)`, where
`p_lines` is `[{order_item_id, final_grams}]`:

- vendor member check, part not held, part status in `accepted` or `preparing`
  (a weight cannot be confirmed after the rider left, or on a cancelled part);
- every line must belong to the part, must be a weight item, and `final_grams`
  between 1 and a technical ceiling;
- write one `order_item_price_events` row per line, then recompute the line
  total as `price_per_kg * grams / 1000` rounded half up (the same rule the cart
  uses), the part's `items_total`, and the order's totals;
- recompute the part's `discount` with the same promo split it already carries
  (0028) rather than leaving a stale discount;
- no ledger entry here: the ledger is written when the part is delivered or
  collected (0015/0024), and those read the final totals, so the cash the rider
  collects is right by construction. A correction after delivery is a reversing
  entry, never an edit.

Errors as `vendor_order:<code>`: `not_your_order`, `not_weight`, `wrong_step`,
`invalid_weight`.

### The screen

A weight line on the card shows "estimated" next to its price while no final
weight exists. A "Confirm weight" button on the preparing card opens one small
sheet: one row per weight line, a grams field prefilled with the customer's
chosen option, and the recalculated line total under it. Saving calls the one
function and the card re-renders from the server's answer, exactly like accept
and ready do now.

### What Ali has to decide

1. Can the vendor confirm weight before accepting, or only after (this note
   assumes after accept, during preparing)?
2. Is there any lower or upper band the customer should see, or is any final
   weight accepted with no message?

## 2. Scheduled orders (spec: same day only, AGREED 3 Dec 2026)

What exists: `orders.scheduled_for`, `order_parts.release_at` (equals the placed
time for an ASAP order today), and the settings `scheduled_dispatch_lead_min`
(30), `scheduled_free_cancel_before_min` (60), `scheduled_min_lead_min` (60),
`scheduled_vendor_release_min` (60).

### The server side

- `vendor_board` gains a second bucket: parts for the branch whose
  `release_at` is still in the future, ordered by `release_at`, capped at the
  day. The live columns keep only parts whose `release_at <= now()`, so a
  scheduled order does not sit in "New" all afternoon waiting for a countdown
  that means nothing.
- The board payload carries `scheduled_for` and `release_at` per card so the
  card can print the slot.
- Accept and reject stay the same actions, on the same function: the spec says
  the vendor accepts as usual, and the dispatch clock starts at `release_at`
  (0026 already writes `accepted_at`; the alert job reads `release_at`).
- A reminder before the slot is a push, not a dashboard timer: the vendor
  dashboard must not poll (Ali 52847765). It belongs with the push work, not
  here.

### The screen

A "Scheduled" tab next to the three live columns, listing the day's upcoming
orders by slot time, with the same card minus the accept countdown (there is
nothing to race) and a "Move to live now" affordance only if Ali wants one.

### What Ali has to decide (Q-M in rules-v1)

1. If the vendor is closed at the chosen slot time, does the order get blocked
   at checkout, or does the app offer the next open time?
2. How long before the slot does the order land in the live board:
   `scheduled_vendor_release_min` is seeded at 60, is that the number?
3. Can the vendor start a scheduled order early when the kitchen is free?

Until those are answered, `order_parts.release_at` stays what it is today and
nothing in the dashboard reads it as a slot.
