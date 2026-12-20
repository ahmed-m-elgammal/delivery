# QA pass on plan v2

Adversarial review of `docs/plan-mart-home-kitchen-and-chat-v2.md`, read against `main` at `0cb7de8` and the code the plan touches. Nothing in the repo was changed.

Tags: **[plan]** gap in the plan, **[code]** gap in the code the plan does not mention, **[decide]** Ali must choose, **[test]** a test that should exist before the phase ships.

## Phase 1 - hiding your own address

- **[code]** A hidden shop's part loses its name on the customer's own screens. Both order reads embed `vendors(name)` through the API (`packages/orders/lib/src/data/supabase_orders_gateway.dart:166-176`), so hiding the vendor row makes `vendorName()` return `''` (`orders_mapper.dart:26`) on tracking and in past orders. That is the same symptom the code was already fixed for once (0217, Ali 61983027). Needs a security-definer name read for the caller's own orders, plus a test.
- **[decide]** Is the Mart orderable at all? Phase 1 makes the card and the items unreadable, so a customer with the link cannot build a cart, yet phase 3 says it "takes an order from anyone who has the link". Either the card stays readable by id and only the list and search skip it, or the Mart is Ali-only.
- **[code]** `branch_closures.reason` is free text and vendor-writable, and the plan leaves closures readable on purpose (`0017:89`). A closure reason can carry the address. Scrub it or drop the reason from the public read.
  > **Checked against main at `0cb7de8`, 20 December 2026:** the substance holds and one detail is out of date. `branch_closures.reason` is not free text any more: it was converted to `jsonb` in `supabase/migrations/0042_branch_hours_write.sql:30-37`, and the write path refuses anything that is not a JSON object (`:150-152`). It is still vendor-writable, so a vendor can still type an address into it and the risk stands.
- **[code]** `is_test` (0159) already keeps a vendor off the list, page and search without touching RLS. `is_hidden` will sit next to it on `/admin/vendors` and mean something else. Two ticks that look alike, one leaks the address: consolidate or label them.
  > **Checked against main at `0cb7de8`, 20 December 2026:** "off the page" is wrong. `is_test` keeps a vendor out of `catalog_vendor_cards` (`supabase/migrations/0159_test_vendors.sql:139`) and `search_dishes` (`:188`) and touches no row policy, so a test vendor's branch row and items are still readable through the API, which is the leak this bullet is about. The point about two ticks that look alike stands.
- **[test]** The four reads listed are right but short. Add `catalog_vendor_cards` by id, `search_dishes`, the customer's own order read, and an anon column probe once phase 3 lands.
- **[plan]** Nothing says what `place_order` does with a hidden vendor (`0166:149-155` checks only active, open, available). Decide, and name the rider pool and the vendor's own dashboard as unaffected.

## Phase 2 - chat

- **[decide]** The send function admits an admin; the screen list says an admin "cannot post". Pick one (support will want to post).
- **[plan]** A held order's part is invisible to the vendor (`0025:44-46`), so a message on a flagged customer's held order is read by nobody at the shop. Refuse the send (`part_chat:held`) or let the shop read the thread without the order.
- **[plan]** The scrub cannot keep the promise it makes. A string matcher catches the address typed out; it misses "the building with the blue door behind the mosque", and an address split across two messages. Keep the scrub, soften the claim in the vendor's copy.
- **[plan]** No answer for a shop that never opens the thread. No push was decided, and the only escalation is Help to Ali's WhatsApp, which rules 6.2 defines as a cancel route. Say what the customer sees after a day of silence.
- **[code]** "Gone for good" is not true in the backups: the nightly `pg_dump` to R2 keeps every message with no retention (`.github/workflows/db-backup.yml`, `docs/production-go-live.md:477`). Say "gone from the app", or add a dump retention.
- **[code]** The clock is the last terminal event, and a part can sit non-terminal for ever (no auto-cancel, and the vendor alert repeats indefinitely). An order that never finishes never deletes its chat. Add a fallback expiry.
- **[test]** The boundary: a message at 47:59:59, a message sent while the sweeper runs, and a cancel landing between the send function's two checks.

## Phase 3 - the Mart

- **[code]** The Mart's money has no home. A Mart order writes `vendor_food_due` at delivery (`0105:43-50`) and `admin_settlement_accounts('vendor')` lists every vendor with a balance (`0059:149-161`). The plan calls that a table to keep the Mart out of; it is a function and nothing filters it, so the Mart shows up owed money that can never be settled. Decide: no ledger entry for the Mart (its takings then vanish from reports), or a row Ali clears as a no-op.
- **[code]** `cost_price` on items is public. `0033` grants select on every column to anon, and `items_read` is row-level (`0022:56`), so `GET /items?select=cost_price` answers for any active shop. Column-level revoke or a separate cost table. Same for `stock_qty` in phase 4.
- **[code]** The margin card counts gross. `order_items` keeps lines later cancelled and orders later cancelled, and `unit_price x quantity` ignores promos. Exclude cancelled lines and subtract the discounts.
- **[plan]** The notice is admin-set, but `vendors.description` is vendor-writable and nothing draws it. A vendor types "packaged goods only" into the field the page never shows. Say which field is drawn and who writes it. Also: "no app change beyond that" is an app change (vendor page and card, both languages, a golden test).
- **[test]** A Mart order end to end: it must not appear as a vendor owed money, and the rider's earning must be right with commission 0.

## Phase 4 - stock

- **[code]** Two restore paths are missing. `admin_cancel_order` cancels every open part and stamps the lines (`0199:44-45`) and restores nothing; a pickup nobody collects has no step at all. Both leave stock down for ever.
- **[code]** Make the restore idempotent per line. A customer cancel and a vendor reject can land on the same part at once; two restores is phantom stock, which phase 5 then turns into a wrong bill.
- **[plan]** One low-stock line kills the whole order. `place_order:out_of_stock` refuses the order, where a single unavailable item already refuses the whole quote (`0167:80-81`). Decide: refuse the line, like phase 5, or the order, and if the order, say it in the cart before the confirm tap.
- **[code]** A new code needs copy in three places or the customer reads raw text: the fixed map in `packages/cart/lib/src/presentation/checkout_failure_text.dart`, both ARB files, and a `quote_cart` code if the check rides `place_order_lines`, which the cart also calls.
- **[decide]** A purchase turns a hand-switched sold-out item back on (the plan says so, via `set_item_availability` at `0052:66`). A vendor who took a dish off the menu on purpose gets it re-listed by recording stock. Either the switch remembers why, or a purchase only clears a zero-stock sold-out.
- **[plan]** Who writes `stock_qty`. The plan keeps it in step and also puts a count field on the dashboard; one direct write and the column and the movements disagree. One function writes both, no direct update, and a test that they match after every path.
- **[test]** Migration day: open orders placed before phase 4 were never counted down, so a cancel after the switch restores stock that was never taken. Start each counted item with a baseline movement.
- **[test]** Two customers, one bag. The suite has no two-session harness (no dblink or pg_sleep in 164 test files), so the row lock cannot be proved today. Either add one, or say the guarantee is unproven.

## Phase 5 - a missing item

- **[code]** The guard is on the mark, not the cancel. Mark at 11:58, rider picks up 11:59, sweep at 12:01 moves the bill after the cash was collected, and the ledger written at delivery (`0060:43`, `0105:43-50`) keeps the old amount. Re-check pickup at cancel time and refuse rather than move money after the bag.
- **[code]** The bill is recomputed, the discount is not. `order_parts.vendor_discount` and `promo_discount` and `orders.discount_total` are set at placement; recomputing only `items_total` and `total_payable` can leave a discount bigger than the food, and the rider's cash (`0105:47-55`) can go negative, which Q55 forbids. Recompute the promo too and clamp at zero.
- **[decide]** The last line out. Nothing says what an empty part does: cancel the part (and the order if it is the only one) and tell the customer, or deliver nothing and collect the fee. Otherwise the rider is sent to a shop with nothing to carry.
- **[plan]** No undo. `unavailable_at` is written once and the sweep cancels at 3 minutes; a mis-tap costs the customer a line. Add a clear inside the window.
- **[code]** The vendor's card cannot carry the control. `vendor_board_card` returns lines as name and quantity only, with no line id, and hides cancelled lines (`0058:49-56`). Return the `order_item` id, the unavailable and cancelled state, and the pickup state.
- **[code]** The push needs a writer and a rule change. Only a change to `orders.derived_status` writes a notification (`0047:47-70`), a cancelled line is not one, and AGENTS.md says 0047 is the only writer. The table already has `part_id`, `type` and `params` (`0011:2-16`), so the shape exists; the plan must amend AGENTS.md and add the app's rendering.
- **[code]** A pickup order has no "picked up", so the guard says nothing for pickup, where the part goes ready then collected and the customer may already be at the shop. Add a pickup guard and its copy.
- **[code]** Phase 5 will make finished orders read as "placed": `derive_order_status` answers `placed` for one delivered part and one cancelled (`0016:19-35`). The plan uses that fact for the chat clock and leaves the screen wrong, so this phase ships a new way to produce a visible bug. Fix it here.
- **[test]** A line cancelled with a percent promo, a free-delivery promo and a vendor-funded promo, plus a cancel landing while the customer is on the tracking screen.

## Phase 6 - home kitchens (held)

- **[plan]** Phase 1 hides rows; a home kitchen needs fields hidden, not the row. Phase 6 says the phase-1 rule hides her branch row, vendor row and catalogue, then says the customer gets her name, photo, items and hours. Both cannot hold. Her rule is column-level (a customer view or card without address, phones, location), which is a different migration from phase 1's.
- **[code]** Her address is already in the customer-facing function and page: `catalog_vendor_cards` returns `branch_address`, `branch_phones`, `lat` and `lon` (`0228:39-50`), and the shop page reads `vendor_branches.address`, `address_i18n` and `phones` directly (`supabase_catalog_gateway.dart:83-89`). Both must change for her, and so do the cart's Call/WhatsApp row and the map pin.
- **[decide]** The rider gets her door. Necessary, but he is the one stranger with her address and nothing says what happens if he keeps it. Say it in her onboarding, and consider holding the flat number until pickup.
- **[plan]** A slot that goes wrong: she pauses, closes or goes offline at the slot, or her prep is 20 minutes and travel 20 on a 30 minute floor. Say what happens at the slot: refuse, auto-cancel, or leave it late.
- **[plan]** The last slot is a race. Two customers at the last place, `place_order:slot_unavailable` refuses the second (good), but the cart must re-check at confirm and the lock must be on the slot, not on the vendor. The trust mark also never lapses: `trust_checked_at` has no shelf life and a kitchen can move.
- **[plan]** "Delivery only" is a cart refusal that needs a code in the same fixed map and copy before the customer toggles pickup.

## Where the phases join

- **[plan]** Stock restore against the missing-item sweep. The sweep cancels a line, so stock should come back, but the shop just said it ran out, so it must not. Decide: does marking a line out write a movement of -1, and does the sweep restore? If both, the item goes back on sale after the shop said it was gone.
- **[decide]** Two costs, one number: `items.cost_price` (phase 3's card) and the unit cost on a purchase (phase 4). Say which wins: last purchase, weighted average, or the card uses movements only.
- **[plan]** Phase 2's thread closes on a phase 5 cancel, so it goes read-only exactly when the customer wants to ask why the bill changed. Keep a cancelled part's thread writable for the retention window, or the line-cancel push must carry a way to ask.

## The five that would hurt most

1. **A line cancelled after the bag left.** The sweep's only guard is on the mark, so the bill can change after the rider has the cash, and the ledger keeps the old amount: the customer pays the wrong money at the door and the shop is credited food nobody got.
2. **Discounts not recomputed when a line is cancelled.** A promo can outlive its food and `total_payable` or the rider's cash can go negative, which Ali's own rule Q55 forbids.
3. **`cost_price` readable by anyone with the app's public key.** His buy price per item, and later his stock count, answered by a URL, for every shop, to a competitor.
4. **A hidden shop loses its name on the customer's own order, and the Mart cannot be ordered from the link at all.** The plan's headline, "hidden and alive", fails on the first order it takes.
5. **Stock that drifts.** Admin cancels restore nothing, a purchase re-lists a dish the vendor took off, and two restores make phantom stock that phase 5 then turns into a wrong bill.
