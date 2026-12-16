# The admin dashboard, as built

What Ali's dashboard does today: every screen, what each one reads, the writes it
can make, and the states those writes are allowed on. It describes the code in
this repo, not the plan in `docs/spec-v3.1.md`; where the two differ, the
difference is listed at the end.

The dashboard is the `admin` area of the one Next.js app in `web/` (the vendor
area is the root route). Every page lives under `web/src/app/admin/` and renders
one feature folder from `web/src/features/admin-*`. Arabic is the default and
English is the switch, both with RTL, and every string comes from
`web/src/i18n/`.

## Who may use it

Every admin function starts by asking `is_admin()` for the caller
(`admin_orders_guard()` for the order screens, `money_require_admin()` for the
money screens), and refuses with `not_admin` otherwise. Admin identity is a row
in `user_roles`, never an email domain. There is no client-side gate: a session
without the role still renders the screens, and the refusal is what it sees on
each of them, so the rule lives in the database and not in the browser.
`/admin/admins/` is the only screen that can add another admin, and it does it
through the `invite-admin` function, which checks the caller's own approved admin
row before it creates anything.

Every write that touches money, order status, dispatch, roles or settings is a
server function in `supabase/migrations/`, so the browser never decides a total
or a step. The one exception is the offers pop-up table: `/admin/offers/` writes
`offer_popups` rows directly on the admin session, under the table's own RLS
policies.

## The screens

| Screen | Route | Reads | Writes |
| --- | --- | --- | --- |
| Overview | `/admin/` | `admin_overview` | nothing |
| Live board | `/admin/board/` | `admin_open_orders`, then Realtime | assign a rider, cancel an order |
| Orders | `/admin/orders/` | `admin_orders_page`, `admin_orders_search`, `admin_held_orders` | assign, cancel, release a hold, record a refusal |
| Vendors | `/admin/vendors/` | `admin_vendors_list` | `admin_create_vendor`, `admin_set_vendor_status`, `admin_assign_vendor_staff_by_email` |
| Menu approvals | `/admin/approvals/` | the pending `item_edits` rows | `approve_item_edit`, `reject_item_edit` |
| Riders | `/admin/riders/` | `admin_riders_list`, `admin_list_role_codes` | `admin_create_rider`, `admin_decide_rider`, `admin_link_rider`, `admin_create_role_code`, `admin_revoke_role_code` |
| Cash settlement | `/admin/settlements/` | `admin_settlement_accounts`, `admin_ledger_statement` | `admin_settle`, `admin_payout` |
| Customers | `/admin/customers/` | `admin_customers` | nothing |
| Promos | `/admin/promos/` | `admin_promos_list`, `admin_vendor_promos` | `admin_create_promo`, `admin_update_promo`, `admin_set_promo_active`, `admin_approve_vendor_promo`, `admin_reject_vendor_promo` |
| Offers | `/admin/offers/` | `offer_popups` | `offer_popups` rows |
| Analytics | `/admin/analytics/` | `admin_cash_position`, `admin_revenue`, `admin_rider_economics` | nothing |
| Growth | `/admin/growth/` | `admin_promo_effect`, `admin_vendor_margin`, `admin_customer_trend` | nothing |
| Dispatch | `/admin/dispatch/` | `admin_dispatch_gaps` | nothing |
| Stuck orders | `/admin/stuck/` | `admin_stuck_orders` | nothing |
| Ops | `/admin/ops/` | `admin_ops_timing`, `admin_vendor_quality`, `admin_refusal_cost`, `admin_held_orders` (the held figure) | nothing |
| Audit log | `/admin/audit/` | `audit_feed` | nothing |
| Settings | `/admin/settings/` | `settings`, `list_settings_history` | `update_settings` |
| Admins | `/admin/admins/` | `admin_admins_list` | `invite-admin` |

Each feature folder is `domain/` (types and the repository interface), `data/`
(one Supabase implementation and a fixture for a build with no backend) and
`presentation/` (one hook per screen, plus the components that render it). The
composition root, `data/index.ts`, picks the Supabase implementation whenever the
build carries a Supabase URL and key, and the fixture otherwise; the demo build
is the only one that shows the "Demo data" pill.

## What an admin can do to an order, and when

The card's buttons are decided twice: the screen hides what can never work
(`web/src/features/admin-orders/domain/order-actions.ts`), and the server refuses
anything the screen missed. The server is the one that counts.

**Assign a rider.** Only on an order that is a platform-rider delivery, that is
not final, and whose status is not yet picked up or on the way.
`admin_assign_rider` puts the rider on every open delivery part of the order,
records one accepted `dispatch_offers` row per part, touches the order row so
every board updates, and writes an `audit_log` row. The rider has to be approved, online, and not linked
to a vendor; otherwise the call answers `rider_unavailable`. Once a bag is
`picked_up` or `on_the_way` it cannot be moved, because the cash row at delivery
follows the part's rider: the call answers `already_picked_up` when every open
bag is already with its rider.

**Cancel an order.** On any order that still has an open part, at any open step,
with no cancel window and no vendor lock. The reason is optional and capped at
200 characters. One `cancelled` event per open part, the part's items cancelled,
the order row marked cancelled, and an `audit_log` row naming the admin. An order
whose parts are all final answers `already_final`.

**Release a hold.** A flagged customer's order is placed with
`needs_confirmation_call` set, and every part of it is held: the vendor board, the
vendor's own reads and the stuck list all skip a held part. `admin_confirm_order`
releases it, and it is the only writer of `orders.call_confirmed_at`. The note is
required, because the audit row is what answers "why was this released". The
release un-holds the parts, gives the acceptance a part with nothing to prepare
would have had at placement (recorded as the system, with the cancel window
intact), and writes an `audit_log` row. A released hold is not a hold: the flag
comes down, and the table's own constraint stops it being set again.

**Record a refusal.** On one vendor part of an order, while that part is not
final and carries no refusal yet. `admin_record_refusal` writes the `refusals`
row, which is what writes the money (below), then cancels the part through an
`order_events` row and cancels its items, and writes an `audit_log` row. The
reason is optional and capped at 200 characters. A part already closed answers
`refusal_part_closed`; a second refusal on the same part answers
`refusal_already_recorded`.

Assigning, cancelling and releasing answer with the order as the card draws it
(`admin_order_json`), so the screen redraws from the server's answer instead of
guessing; a recorded refusal answers with the refusal's id and the screen
re-reads the row. The failure codes are `admin_orders:<code>` and the screen
words each one; no server text reaches a person.

## Refusals: who pays

One refusal at the door writes these ledger entries, all from
`record_refusal_ledger`, all integer piasters:

| Entry | Account | Sign | What it is |
| --- | --- | --- | --- |
| `refusal_fee` | customer | + | the delivery fee after its discount, once per order |
| `refusal_food_due` | customer | + | the food on the refused part that needs preparation (non-returnable) |
| `refusal_food_due` | vendor | + | the same food, owed to the vendor, so the vendor is paid whether or not the customer ever pays |
| `platform_fee` | platform | + | the commission, from the original fee, taken once per order |
| `rider_earning` | rider | - | the fee minus the commission, as on any other order |

So the payer map is: the customer pays the fee and, for non-returnable food, the
food; the vendor is credited the food either way; the rider earns as normal; the
platform keeps its commission and carries the unpaid debt. Food on a returnable
item (`needs_preparation` off) is not charged to anyone: the rider brings it back
and only the fee is owed. Pickup parts and own-rider vendor parts write no
entries at all, and a pickup no-show still counts as a refusal for the flag while
writing nothing.

What the dashboard shows of it: the Ops screen's refusal card
(`admin_refusal_cost`) splits a period's refusals into delivery fees not paid,
food not paid for, and the vendor credit, grouped by customer or by rider; the
Customers screen shows each customer's refused orders inside the window and the
flag that follows from the count; the Settlement screen's account statements list
the entries one by one. The customer's outstanding balance blocks their next
order at `place_order` (`place_order:outstanding_debt`).

Two things are decided and not built: **waiving** a customer's debt from the
dashboard (there is no function and no control), and **blocking** a customer
(`users.is_blocked` is read by `place_order` and written by nothing). Both are
listed in `docs/open-items.md`.

## The audit trail

`/admin/audit/` reads one view, `audit_feed`, which is `audit_log` plus
`settings_history` in the page's own shape, both admin-only through the view's
`security_invoker`. A row carries who, what, which table and row, a `diff` of
what changed, and when; the screen turns the code into words and keeps a typed
reason as typed.

The actions the dashboard writes today: assigning a rider, cancelling an order,
releasing a hold, recording a refusal, settling cash, paying a rider out, creating,
editing, suspending or approving a vendor, handing out vendor staff access, linking
a rider to a vendor, clearing an account deletion request, creating or changing a
promo, approving or refusing a vendor promo, granting the admin role, and the
rider-role decisions. The filter offers them in five families (orders, riders,
vendors, money, settings) instead of as loose codes; an action code the filter
does not list still appears in the trail as its raw code.

A refused call writes nothing, because every one of these functions raises before
its insert.

## Settings

`/admin/settings/` edits one row per key in `settings`, and `update_settings`
checks every value against `setting_rules` before it writes, so the screen and the
server agree on bounds. Every change lands in `settings_history`, which is what
puts a change to the commission or the delivery fee on the audit page beside the
actions.

The keys the screen can edit are listed in
`web/src/features/settings/domain/setting-definitions.ts`. A key that is defined
and seeded but read by nothing yet is shown with its bounds and cannot be
changed, and the screen says so instead of promising an effect the product does
not have; `tools/check_settings_read.py` keeps that list honest. Today that
covers the four `scheduled_*` lead times, `pickup_hold_min`,
`unavailable_item_cancel_min` and `eta_speed_kmh`.

Two keys that shape the service area, `service_area_city` and
`service_area_governorate`, are seeded and have no screen: changing them is SQL.

## Cash settlement

One balance per account, the sum of its ledger entries, settled in whichever
direction it points. `/admin/settlements/` lists every rider and every vendor with
its balance and its last settlement (`admin_settlement_accounts`), shows one
account's entries newest first (`admin_ledger_statement`), and records the money:

- `admin_settle` records cash handed in. The amount is positive and may not
  exceed the balance.
- `admin_payout` records money paid out, with the method the admin says the money
  moved by (`cash` or `wallet`).

Each one writes one `settlements` row and one `settlement` ledger entry, the entry
being the negation of the row, so the balance walks back to zero from either side.
Nothing is edited: a correction is a new entry. Riders linked to a vendor are not
on the settlement list, because their orders carry no money for the platform. The
model, the worked examples and what is deferred are in
`docs/rider-money-model-v1.md`.

## Vendors

`/admin/vendors/` creates a vendor (name in Arabic and English, slug, type,
delivery mode) as a draft with one branch, changes its status between draft,
active and suspended, and links a staff owner by the email on their `users` row.
Activation is refused unless the vendor has a staff login and an open branch, so a
vendor cannot go live with nobody able to run it. Suspending and approving write
an audit row each.

The screen does not edit a vendor's name, delivery mode, pickup support or
commission override; the server can (`admin_update_vendor`) and no screen calls
it. A vendor's menu changes are approved or refused on `/admin/approvals/`, one
row per proposal, with the before and after on the card; the sold-out switch and
an item's picture are the two changes that go live without passing through it.

## Riders

`/admin/riders/` lists everyone who has asked for or holds driver mode, with their
vendor link, whether they are online and the cash they still owe, and decides each
request: approve, reject, revoke or restore. It links a rider to one vendor or
unlinks them, and it creates a rider from an email that already has a login.

Access codes are the other door. `/admin/riders/` makes a code with a number of
uses and an expiry, lists the codes with who redeemed each one, and revokes one.
A rider redeems the code in the app, which grants the rider role and nothing else;
the role can never be admin, and `grant_admin` stays the only way to that. The
row the rider types the code into is behind the `rider_self_signup_enabled`
setting, so the door can be shut without a release, and shutting it leaves the
riders already through it alone.

## Admins

`/admin/admins/` lists the admins and invites another by email. The invite goes
through the `invite-admin` function, which verifies the caller's session with the
auth server, re-reads their approved admin row, refuses anyone else before it
creates anything, and then grants the role through `grant_admin`, the one writer
of an admin role. Every grant leaves an `admin_granted` row in the audit trail.

## Reports

Read-only, all from server functions, all over a period the screen switches:
Analytics (cash position, revenue, rider economics), Growth (promo effect, vendor
margin, customer trend), Dispatch (hours that go unassigned), Stuck orders (parts
sitting too long), Ops (timings, vendor quality, refusal cost, held orders) and
Overview (the day's figures, with a CSV export of the table it shows). None of
them writes anything.

## Where this page and the spec disagree

- The spec's day-one admin list says delivery fee settings are per vendor. The
  fee mode, base fee, per-km rate and vendor gap are one global set of settings;
  only the vendor's own commission override column survives, and it is inert for
  money (`docs/rules-v1.md`, Q46; `docs/rider-money-model-v1.md`).
- The spec lists customer blocks as a day-one admin capability. The flags and the
  confirmation call are built; blocking is not.
- The spec says rider accounts are created by Ali. The dashboard creates one from
  an email, and an access code lets a rider grant themselves the role; both are
  still Ali's to issue.
