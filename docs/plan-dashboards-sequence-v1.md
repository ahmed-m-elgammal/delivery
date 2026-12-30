# Dashboards: the order of work

Merges `plan-dashboards-easy-and-scalable-v1.md` (admin), `plan-vendor-dashboard-v1.md` (vendor) and the two measurement docs into one sequence. Sizes are working days. Nothing here is built yet.

## The principle

Two rules decide the order.

1. **A defect before a feature.** If a shop cannot do something it is already allowed to do, that goes first, however small it looks next to a redesign.
2. **The change that multiplies approvals goes after the approval loop is honest.** Sizes and add-ons turn one price change into six. Doing them while a rejection is silent makes the silence louder.

## Week 1: fix what is broken (1 day)

1. **The sold-out switch, back on the list.** Half a day. `set_item_availability` exists (0052), 0207 records the 16 Dec decision that it goes live without approval, the repository wraps it, the strings are there, and no screen calls it. It was lost on 24 Dec when the price list became a grid. A shop cannot stop selling something in the middle of service.
2. **A new shop gets a real week of hours.** Quarter day. New shops are created with seven days of 00:00 to 00:00 (`0240_default_branch_hours.sql`), so they are orderable at 3am until someone narrows the week.

Neither is a feature. Both are the system doing something the shop did not ask for.

## Weeks 1 to 2: vendor data entry, cheapest first (5 to 7 days)

3. **Duplicate an item.** 1 day. Copy an item and change two fields. Every new item today starts from nothing at 3 taps and 3 fields.
4. **Copy a day of hours, or last week's.** 1 to 2 days. A week is 30 taps with Save below the closures card.
5. **Camera first for photos.** 3 to 4 days. Tap the item, take the photo, it lands on the item, rather than the camera roll and a picker. A whole category in one pass.

Together these take adding twenty items from about two hours to about twenty minutes, which is the number a new shop actually feels.

## Week 3: the console's what-needs-me row (4 days)

6. **Four counts on the console home.** 2 days. Held orders, stuck parts, riders requested, pending menu edits, each tile opening the screen that already lists those rows. Nothing aggregates today: eight queues sit behind eight screens that each count their own rows.
7. **One counts function over all eight sources.** 2 days.

This is the piece Ali asked for and the one that pays back daily, so it comes before the larger menu work.

## Week 4: make the approval loop honest (1.5 to 2 days)

8. **Show the reason a change was refused.** The database already stores it (`item_edits.review_note`, `reject_item_edit` takes a note) and nothing reads it. Today the waiting pill simply disappears and the price reverts, with no notice, no reason and no history, so approval and rejection look identical until the shop reads the number.

## Week 5: sizes and add-ons (6 to 9 days)

9. **Sizes inside one item**, small, medium, large with three prices: 4 to 6 days on the vendor side.
10. **Add-ons defined once and reused** across the menu: part of the same work, plus 2 to 3 days on the admin side.

This is the structural change and it is deliberately late: it multiplies the number of rows the approval queue has to carry, so the queue has to be honest and readable first. A pizza menu goes from about 40 rows to about 14, and a price move becomes one edit.

## Week 6: the two pieces that need decisions (7 to 8 days)

11. **Clear a whole batch of a shop's pending changes.** 3 days. Blocked on Ali's decision: today one pending change per item is enforced by a unique index on purpose, and the admin console has no bulk action anywhere. The only bulk path in the system is the shop's price sheet, which loops one call per item with no transaction and can half-apply.
12. **One order shape and one order card for both dashboards.** 4 to 5 days. `admin_order_json` and `vendor_board` build the same card into two shapes, with three renderers. The screens that already serve both are the ones where the hooks differ and the components do not, so this is real work but not a rewrite, and it starts by choosing one shape.

## Later, and why

- **Saved views** (2 days), **one search box** (4 days), **shop name in the orders search** (1.5 days). All worth having, none of them change what a shop or an admin can do on a Tuesday.
- **The global search over shop names is an ilike scan** until it gets a trigram index. Say so in the build, do not hide it.
- **Do not rebuild what already works.** The orders list and its search are built for growth: cursor paging, indexed, 83 ms on the repo's own 40,000-order data. The live board, stuck list and dispatch gaps only read orders in flight. The vendor's own screens do not break at 200 shops either. What breaks is the queue in front of them.

## What is already fine and gets dropped as new work

- The orders list already finds an order by number, customer name and phone (`orders-search.ts`, `admin_orders_search` 0071, rewritten 0134, extended 0136). Missing only: the shop name, and search from anywhere but the orders list.
- The vendor already sets a whole week of hours in one save (`HoursWeekCard`, `useHoursEditor`).
- The vendor bulk price sheet exists. What blocks it is the approval decision, not its size.

## Decisions needed from Ali

1. Can a whole batch of a shop's pending menu changes be cleared as one decision, or does each stay a separate approval?
2. Does a refusal have to say why, to the shop?
3. Do the two dashboards become one build or stay two?
4. Saved views: whose, and for which lists first?

## The total

About six weeks of work in this order, of which one day is fixing what is broken and about two weeks is the menu model. The one number that matters to a shop is the first two weeks: twenty items in twenty minutes instead of two hours.
