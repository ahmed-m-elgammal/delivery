# The vendor and the admin: Marketak's other half, end to end

This walks the side of Marketak that runs without the customer: the shop's dashboard and the
console that watches it. Every step names the call it makes and the rule that decides it, cited to
the code at `main` in `github.com/ahmed-m-elgammal/delivery`. Citations are `path:line`.

The order's endings live here too, because the shop and the console are the ones who end it:
cancelling, rejecting, refusing, and where the money goes afterwards.

Nothing in this document changes the code. Where the repository's own documents disagree with the
code, section A says so with both citations.

Two words are used throughout:

- **Order**: what the customer placed. It holds one or more **parts**, one per shop.
- **Part**: the unit that actually moves. Every status, every cancel, every refusal and every
  ledger line belongs to a part, not to the order.

The diagram beside this document has six panels: `0` is the step table drawn as a chain, `1` to `4`
are the acts below, `5` is how an order ends, and `6` is the money and the trail. The numbers in
the picture are the numbers in this file.

This is a living map, not a one-off: the picture is generated from `content_vendor_admin.py`, so a
new step is a new row in that file plus a new numbered entry here, and the layout re-runs itself.
Section C at the end says exactly how.

---

## 1. The one idea: a part's life is a table, not a screen

Before any button, there is a table. `status_steps` holds every step of every flow, and for each step
it holds **who is allowed to set it** (`set_by_roles`), whether it is **final** (`is_terminal`), and
whether it is a normal step, a cancel or a reject (`kind`).

- Table: `supabase/migrations/0005_status.sql:9`
- Three flows: platform delivery, the shop's own rider, pickup: `supabase/migrations/0005_status.sql:23`
- The steps and their roles: `supabase/migrations/0005_status.sql:29`

| Flow | Steps, in order | Who may set each | Final |
| --- | --- | --- | --- |
| `delivery_platform` | `placed` → `accepted` → `preparing` → `ready` → `picked_up` → `on_the_way` → `delivered` | system; shop (and system, when the shop is on auto); shop; shop; rider; rider; rider | `delivered` |
| `delivery_own_rider` | the same seven steps | same, except the last three are rider **or** shop | `delivered` |
| `pickup` | `placed` → `accepted` → `preparing` → `ready_for_pickup` → `collected` | system; shop; shop; shop; shop | `collected` |

Every flow also carries two exits, added in the same file:

- `cancelled`, set by **system and admin only**, kind `cancel`, final (`0005_status.sql:37`, `:45`, `:51`)
- `rejected`, set by **the shop only**, kind `reject`, final (`0005_status.sql:38`, `:46`, `:52`)

and a third exit added later, when refusal became its own outcome:

- `refused`, set by **rider, admin, vendor or system**, kind `cancel`, final
  (`supabase/migrations/0212_refusal_codes_and_payers.sql:198`)

One trigger polices all of it. `apply_order_event` refuses an event whose `actor_role` is not named
on that step, refuses any event on a part that is already final, then writes the part's status and
recomputes the order's own status from its parts
(`supabase/migrations/0026_status_event_guards.sql:66`).

That is why no screen can be the rule. The shop's dashboard, the rider's app and the console are all
just callers of the same table.

**The one gap to know about:** a status change and its push are one thing. A trigger on the order row
writes the `notifications` row for the customer, and no other code writes that row
(`supabase/migrations/0317_an_auto_order_announces_itself_once.sql:18`).

---

## Act 1 — A shop comes alive

Two people build a shop: the admin who creates it, and the shop's owner who fills it in. The shop
cannot go live until both have done their half.

**1. The admin creates the shop** · admin
- What happens: a vendor row is created in `draft`, with one branch, and that branch is given the
  default week so the shop is not born closed.
- Call: `admin_create_vendor(type_code, slug, name, delivery_mode, branch_name)` ·
  `supabase/migrations/0240_default_branch_hours.sql:86`
- Rule: slug must match `^[a-z0-9][a-z0-9-]{1,62}$` and be unused; the name needs both Arabic and
  English (`0240_default_branch_hours.sql:99`). The default week comes from `seed_branch_hours`
  (`0240_default_branch_hours.sql:116`).

**2. The admin gives it a login** · admin
- What happens: a person who already has a Marketak account is made the shop's staff owner. The
  vendor dashboard has no sign-up of its own; this row is the door.
- Call: `admin_assign_vendor_staff_by_email(vendor_id, email, 'owner')` ·
  `supabase/migrations/0077_assign_owner_by_email.sql:15`, which calls `admin_assign_vendor_staff`
  (`supabase/migrations/0209_admin_vendor_actions_reach_the_audit_trail.sql:124`)
- Rule: the email must match an existing `users` row or the call answers `vendor:user_not_found`
  (`0077_assign_owner_by_email.sql:33`). Every staff change writes an audit row.

**3. The shop fills in its branch** · vendor
- What happens: the branch's name in Arabic and English, its address, up to five phone numbers, and
  its preparation time.
- Call: `update_vendor_branch(branch_id, name, address, phones, prep_time_min)` ·
  `supabase/migrations/0051_vendor_branch_update.sql:49`
- Rule: name needs at least one language, max 120 characters; address max 300; phones are stripped
  of spaces and dashes, must match `^\+?[0-9]{7,15}$`, at most five, no duplicates
  (`0051_vendor_branch_update.sql:114`); prep time must sit inside the `branch_prep_time_min` and
  `branch_prep_time_max` settings (`0051_vendor_branch_update.sql:124`).

**4. The shop writes its week** · vendor
- What happens: opening hours per weekday, plus one-off closures for holidays.
- Call: `set_branch_hours(branch_id, hours)` · `supabase/migrations/0042_branch_hours_write.sql:40`;
  `add_branch_closure(...)` · `supabase/migrations/0043_branch_closure_cap.sql:24`;
  `remove_branch_closure(id)` · `supabase/migrations/0042_branch_hours_write.sql:169`
- Rule: the week is replaced whole and validated before anything is deleted, at most 42 rows, no
  duplicate weekday-and-opening (`0042_branch_hours_write.sql:69`). A closure must end after it
  starts and may cover at most 366 days, and a branch may hold at most `max_branch_closures`
  (200) closures (`0043_branch_closure_cap.sql:54`).
- The rule that makes hours matter: a shop is open only if some branch is active, today's weekday
  has a shift covering this minute in Cairo time, and no closure covers it
  (`supabase/migrations/0034_catalog_vendor_cards.sql:23`).

**5. The shop pauses, or resumes** · vendor
- What happens: one switch for the whole vendor, with an end time so a closed laptop cannot leave it
  paused all day.
- Call: `vendor_set_busy(vendor_id, busy, minutes)` · `supabase/migrations/0057_vendor_busy.sql:71`
- Rule: minutes between 1 and 1440, or nothing for "until I resume" (`0057_vendor_busy.sql:84`). A
  pause that has run out stops counting by itself (`0057_vendor_busy.sql:35`). While the pause
  stands, **every new part for that shop is refused at insert**, pickup included:
  `order_parts_busy_guard` raises `place_order:vendor_busy` (`0057_vendor_busy.sql:99`).

**6. The shop uploads its logo and cover** · vendor
- What happens: two pictures, live at once, no approval queue.
- Call: the picture goes to the menu-photo worker, `POST /branding?kind=logo|cover`, which stores it
  and answers a key; the dashboard then calls `set_vendor_branding(vendor_id, kind, key)` ·
  `supabase/migrations/0189_vendor_branding.sql:36`
- Rule: the key must be `brands/<this vendor>/<uuid>.(jpg|png|webp)`, so a shop cannot point its
  logo at another shop's file (`0189_vendor_branding.sql:56`). Worker routes:
  `workers/menu-photos/README.md`.

**7. The admin takes the shop live** · admin · decision
- What happens: status moves `draft` → `active`, and the shop appears in the customer app.
- Call: `admin_set_vendor_status(vendor_id, 'active')` ·
  `supabase/migrations/0240_default_branch_hours.sql:124`
- Decision, and the reason a shop cannot go live empty-handed: activation is refused unless the
  vendor has **a staff row** and **an active branch**, answering `vendor:needs_staff_and_branch`
  (`0240_default_branch_hours.sql:138`). Activation also seeds the default week on a branch that has
  none (`0240_default_branch_hours.sql:152`), and writes an audit row with the old and new status
  (`0240_default_branch_hours.sql:158`).
- Suspending is the same call with `'suspended'`; the shop then drops out of the catalogue reads,
  which require `vendors.status = 'active'` (`supabase/migrations/0163_vendor_page_hours.sql:54`).

**8. Facts only the admin may write** · admin
- The branch's map pin: `admin_set_branch_location(branch_id, lat, lon)`; both or neither, and the
  point must be a real one (`supabase/migrations/0235_admin_branch_location.sql:63`).
- The shop's name, type, delivery mode and the auto-confirm flag:
  `admin_edit_vendor(vendor_id, name, type_code, delivery_mode, auto_confirm)` ·
  `supabase/migrations/0316_the_console_sets_the_auto_flag.sql:27`. The audit row records only the
  fields that actually changed (`0316_the_console_sets_the_auto_flag.sql:77`).
- The list the console shows: `admin_vendors_list()` with today's orders, cancelled orders, pending
  menu changes, staff count and the auto flag (`0316_the_console_sets_the_auto_flag.sql:120`).
- A shop cannot add a second branch and cannot move its own pin; both are console work today
  (branch writes in `0051_vendor_branch_update.sql` touch name, address, phones and prep only).

---

## Act 2 — The menu, and the queue that guards it

The shop writes the menu; the admin decides what goes live. Three things skip the queue on purpose:
sold-out, an item's picture, and the shop's logo.

**9. The shop opens its menu** · vendor
- What happens: a paged grid of the shop's items, one column per catalogue.
- Call: `vendor_menu_page(vendor_id, category_id, query, after_sort, after_id, limit)` ·
  `supabase/migrations/0194_item_photo.sql:46`
- Rule: only a member of that vendor or an admin may read it
  (`0194_item_photo.sql:64`); the search is folded so Arabic letter variants match
  (`supabase/migrations/0052_vendor_menu.sql:16`); the page also says whether the item already has a
  change waiting (`0194_item_photo.sql:85`).

**10. The shop proposes a change** · vendor
- What happens: a rename, a price, a size, the preparation switch, a move to another section, an
  archive, or a set of choices. Each becomes one **pending** row. The live item does not change.
- Call: an insert into `item_edits` on the shop's own session, allowed by the row policy
  `item_edits_vendor_insert` · `supabase/migrations/0031_item_edits_insert.sql:11`. Choices go
  through `submit_item_options_edit(item_id, groups, expected)` ·
  `supabase/migrations/0172_option_bounds_at_the_door.sql:48`. A catalogue rename goes to its own
  table through `submit_category_rename(category_id, name)` ·
  `supabase/migrations/0320_category_rename.sql:78`.
- Rule: the policy pins the row to `pending`, authored by the caller, for a vendor they belong to,
  with no reviewer, and to an item of that same vendor (`0031_item_edits_insert.sql:12`). One
  pending change per item, enforced by a unique index (`0052_vendor_menu.sql:84`). There is no update
  or delete policy, so a queued change cannot be withdrawn (`0031_item_edits_insert.sql:9`). Choices
  are bounds-checked before they reach the queue (`0172_option_bounds_at_the_door.sql:102`).

**11. The two changes that go live at once** · vendor
- Sold out and available again: `set_item_availability(item_id, available)` ·
  `supabase/migrations/0052_vendor_menu.sql:66`. Instant, no approval.
- An item's own picture: the image goes to `POST /photos/item` on the menu-photo worker, then
  `set_item_photo(item_id, key)` · `supabase/migrations/0195_item_photo_live.sql:28`. Instant, and
  the key must be `menus/<this vendor>/<uuid>.(jpg|png|webp)` (`0195_item_photo_live.sql:53`).
- Why it is safe to skip the queue: neither changes a price, a name or a choice, which are the three
  things the queue exists for (`docs/rules-v1.md` section 13.3).

**12. The shop photographs a printed menu** · vendor
- What happens: a photo of the paper menu goes up, an AI reader returns a draft of items and prices,
  the shop fixes the draft, and the result lands in the same approval queue as any other new item.
- Call: `POST /photos` on the menu-photo worker (image up to 2 MB, `image/jpeg|png|webp`), then the
  dashboard inserts the corrected rows into `item_edits` (`web/src/features/menu-import/data/menu-import-repository.ts:104`).
- Rule: the worker answers `{photo_key, published:false, draft}`, so nothing is published by the
  upload (`workers/menu-photos/README.md`). The reader's proposals are proposals: they wait for the
  admin like every other new item.

**13. The shop takes a product from the item library** · vendor
- What happens: the shop searches the platform's own catalogue (95,249 products on 41 shelves),
  picks one, sets its own price, and sends it to the queue.
- Call: `library_browse(...)` · `supabase/migrations/0330_the_library_searches_any_word.sql:74`, then
  `library_add_to_menu(vendor_id, code, price)` ·
  `supabase/migrations/0331_the_library_add.sql:34`
- Rule: the screen sends only the code and the price; the name, shelf and picture are read from the
  library row on the server (`0331_the_library_add.sql:10`). A retired product, an unknown code, or
  the same product already pending for this shop is refused
  (`0331_the_library_add.sql:59`). The library itself is written by nothing but the import
  (`supabase/migrations/0327_the_import_writes_the_library.sql:1`).

**14. The admin opens the approval queue** · admin
- What happens: pending `item_edits` rows, each with the before and the after, plus pending catalogue
  renames from `category_edits`.
- Call: a read of the pending rows on the admin session; approving and rejecting are the two
  admin-only functions below (`web/src/features/menu-approvals/data/menu-approvals-repository.ts`).
- Rule: the queue is read-only until a decision. Nothing in it is live.

**15. Decision: approve a change to a live item** · admin · decision
- What happens: the live row finally changes, in one call, with the fields the proposal carried.
- Call: `approve_item_edit(edit_id)` · `supabase/migrations/0170_approve_item_edit_photo.sql:13`,
  which applies the change through `apply_live_item_edit` ·
  `supabase/migrations/0169_live_item_edit_options_photo.sql:14`
- Rule: only an admin may approve (`0170_approve_item_edit_photo.sql:24`); the row must still be
  `pending` (`0170_approve_item_edit_photo.sql:32`); a price must be whole piasters, zero or more
  (`0169_live_item_edit_options_photo.sql:96`); a moved item must land in a live catalogue of the
  same vendor (`0169_live_item_edit_options_photo.sql:75`); `archive` must stand alone and sets
  `deleted_at` (`0169_live_item_edit_options_photo.sql:44`).

**16. Decision: approve a brand-new item** · admin · decision
- What happens: the item is created with its sizes, its choices and its picture, and the catalogue is
  reused by name or created if the shop does not have it.
- Call: the same `approve_item_edit(edit_id)`, taking the new-item branch
  (`0170_approve_item_edit_photo.sql:42`)
- Rule: the proposal needs a name and at least one size with a whole-piaster price
  (`0170_approve_item_edit_photo.sql:43`). A photo must be a stored menu-photo key
  (`0170_approve_item_edit_photo.sql:83`).

**17. Decision: reject** · admin · decision
- What happens: the row is closed with the admin's note, and the live item keeps exactly what it had.
- Call: `reject_item_edit(edit_id, note)` · `supabase/migrations/0032_approve_item_edit.sql:99`;
  a catalogue rename is refused the same way by `reject_category_edit(edit_id, note)` ·
  `supabase/migrations/0320_category_rename.sql:217`
- Rule: admin only, `pending` only (`0032_approve_item_edit.sql:104`). The note is the only thing the
  shop gets back, and the row stays as a record.

**18. The shop's own promo** · vendor → admin
- What happens: a shop can create a promo, but it does not go live by itself.
- Call: `vendor_create_promo(...)` · `supabase/migrations/0143_vendor_create_promo.sql:29`, then
  `admin_approve_vendor_promo(promo_id)` · `supabase/migrations/0142_admin_vendor_promos.sql:86` or
  `admin_reject_vendor_promo(promo_id)` · `supabase/migrations/0142_admin_vendor_promos.sql:111`
- Rule: a vendor promo waits for the admin, the same shape as the menu queue
  (`docs/rules-v1.md` section 13.4).

---

## Act 3 — The order arrives at the shop

This is the part the shop actually works with: a card appears, and the shop decides whether to take
it. Two other things can happen without the shop touching anything.

**19. The customer places the order** · customer
- What happens: one order, one part per shop, every part at `placed`, and a cancel deadline stamped
  on each part.
- Call: `place_order(address_id, lines, promo_code, fulfilment, idempotency_key)` ·
  `supabase/migrations/0232_order_level_note.sql:19`
- Rule: the customer needs a complete profile and no outstanding debt
  (`0232_order_level_note.sql:90`); the deadline is `now() + cancel_window_min`, five minutes by
  default (`0232_order_level_note.sql:298`); each part records whether its items need preparation
  (`0232_order_level_note.sql:286`); a flagged customer's order is stamped
  `needs_confirmation_call` and its parts are held (`0232_order_level_note.sql:244`).

**20. Decision: does anything in this part need the kitchen?** · system · decision
- No: the system writes `accepted` at placement, so dispatch can start immediately. The shop never
  sees an accept button for that part.
- Yes: the part waits for the shop.
- Call: the `accepted` event written inside `place_order` ·
  `supabase/migrations/0232_order_level_note.sql:319`
- Rule: `needs_preparation` is per item and per part
  (`supabase/migrations/0119_auto_accept_parts_without_preparation.sql:10`); the system is allowed to
  set `accepted` because that step names it (`0119_auto_accept_parts_without_preparation.sql:16`).

**21. Decision: is this shop on auto?** · system · decision
- What happens: if `vendors.auto_confirm` is on, the part is accepted, put in preparation and marked
  ready in the same breath the order lands. The customer is not told about the two middle steps.
- Call: the trigger `auto_confirm_part`, which runs the same `order_part_advance` a tap runs ·
  `supabase/migrations/0315_a_shop_can_confirm_its_own_orders.sql:236`
- Rule: never on a held part, never on a pickup part (`0315_a_shop_can_confirm_its_own_orders.sql:248`);
  a failure inside it is written to the audit trail and the part simply waits for the shop
  (`0315_a_shop_can_confirm_its_own_orders.sql:271`); the intermediate pushes are suppressed only
  when every shop on the order is on auto
  (`supabase/migrations/0317_an_auto_order_announces_itself_once.sql:31`).

**22. The shop opens its board** · vendor
- What happens: one card per live part for one branch, plus today's refused parts, today's sales and
  the pause state.
- Call: `vendor_board(branch_id)` · `supabase/migrations/0217_refusal_display_surfaces.sql:215`
- Rule: held parts are invisible to the shop (`0217_refusal_display_surfaces.sql:236`), and so are
  final ones (`supabase/migrations/0058_vendor_actions_and_history.sql:74`). Each card carries the
  accept deadline, computed as the release time plus `vendor_alert_min`
  (`supabase/migrations/0233_order_note_on_the_screens.sql:102`).

**23. Decision: is this card the shop's to move?** · vendor · decision
- Call: the guard at the top of `vendor_order_action(part_id, action, prep_min)` ·
  `supabase/migrations/0315_a_shop_can_confirm_its_own_orders.sql:204`
- Rule: a signed-in caller only; an unknown part and someone else's part answer the same way, so an
  id cannot be probed; a held part answers like a stranger's
  (`0315_a_shop_can_confirm_its_own_orders.sql:217`).

**24. The shop accepts** · vendor
- What happens: two events at once, `accepted` then `preparing`, and optionally a preparation time.
- Call: `vendor_order_action(part_id, 'accept', prep_min)` → `order_part_advance(...)` ·
  `supabase/migrations/0315_a_shop_can_confirm_its_own_orders.sql:65`
- Rule: only from `placed` (`0315_a_shop_can_confirm_its_own_orders.sql:100`); prep minutes between 1
  and 240 (`0315_a_shop_can_confirm_its_own_orders.sql:141`). The order row is locked before the part
  row, the lock order every order-level writer uses, so a cancel cannot race the accept
  (`0315_a_shop_can_confirm_its_own_orders.sql:87`).

**25. The shop marks it ready** · vendor
- What happens: the bag becomes `ready` (or `ready_for_pickup` on a pickup order) and, for platform
  delivery, it appears in the riders' list.
- Call: `vendor_order_action(part_id, 'ready')`
- Rule: only from `accepted` or `preparing` (`0315_a_shop_can_confirm_its_own_orders.sql:118`). If
  another bag of the same order already has a rider, the new bag goes to that same rider, with an
  offer row, an audit row and a push (`0315_a_shop_can_confirm_its_own_orders.sql:161`).

**26. Decision: the shop rejects** · vendor · decision
- What happens: the part ends at `rejected`, the customer is told, and the rest of the order stands.
- Call: `vendor_order_action(part_id, 'reject')` → the `rejected` event ·
  `supabase/migrations/0315_a_shop_can_confirm_its_own_orders.sql:151`
- Rule: allowed from `placed`, `accepted`, `preparing` or `ready`, and **only while no part of that
  order has a rider** (`0315_a_shop_can_confirm_its_own_orders.sql:108`). Once a rider is on the
  order the window is shut and the call answers `vendor_order:rider_assigned`
  (`0315_a_shop_can_confirm_its_own_orders.sql:115`). A rejection carries **no reason**: the action
  takes no reason argument and the event's `meta` is null
  (`0315_a_shop_can_confirm_its_own_orders.sql:220`). No money is written for a rejected part.
- What the customer sees: `اترفض` (`packages/orders/lib/l10n/orders_ar.arb:109`).
- What is not built: the agreed choice to continue with the other shops or cancel all. A rejection
  ends the part and the rest carries on without asking anyone (`docs/rules-v1.md` section 6.4).

**27. The shop walks its own steps** · vendor
- Own-rider delivery: `picked_up`, then `on_the_way`, then `delivered`, all by the shop.
- Pickup: `collected`, which moves the part from `ready_for_pickup` and closes it.
- Call: `vendor_order_action(part_id, 'picked_up' | 'on_the_way' | 'delivered' | 'collected')`
- Rule: the three delivery steps answer `not_own_rider` unless the part belongs to a shop that
  delivers with its own riders (`0315_a_shop_can_confirm_its_own_orders.sql:127`); `collected`
  answers `not_pickup` unless the part is a pickup (`0315_a_shop_can_confirm_its_own_orders.sql:123`);
  each step must come from the one before it (`0315_a_shop_can_confirm_its_own_orders.sql:128`).

**28. The customer is told** · system
- What happens: every status event writes one notification row for the customer, and the app renders
  it from the step's own key.
- Call: the trigger `enqueue_order_status_notification` on the order row ·
  `supabase/migrations/0317_an_auto_order_announces_itself_once.sql:18`
- The Arabic the customer reads on the timeline: `اتبعت` `اتقبل` `بيتحضّر` `جاهز` `جاهز للاستلام`
  `الطيار استلمه` `في الطريق` `اتسلم` `اتلغى` `اترفض` `اترفض من العميل`
  (`packages/orders/lib/l10n/orders_ar.arb:84` to `:120`).

---

## Act 4 — The admin's hands on the order

The console does four things to a live order: move it to a rider, release a hold, cancel it, or record
what happened at the door.

**29. The admin watches** · admin
- Calls: `admin_open_orders(limit)` for the live board
  (`supabase/migrations/0114_admin_open_orders_by_status.sql:30`), `admin_orders_page(status, cursor,
  size)` for the paged list (`supabase/migrations/0053_admin_orders_rpc.sql:112`), and
  `admin_orders_search(...)` for the search box.
- Rule: every one of them starts at `admin_orders_guard()`, which asks `is_admin()` and refuses with
  `not_admin` otherwise (`supabase/migrations/0053_admin_orders_rpc.sql:25`). There is no client-side
  gate: a session without the role still renders the screen and reads the refusal.

**30. The admin puts a rider on it** · admin
- Call: `admin_assign_rider(order_id, rider_id)` ·
  `supabase/migrations/0137_admin_assign_skips_picked_up.sql:10`
- Rule: the rider must be approved, online, and not linked to a vendor
  (`0137_admin_assign_skips_picked_up.sql:22`); it writes one accepted offer per open platform part
  and skips any part already `picked_up` or `on_the_way`
  (`0137_admin_assign_skips_picked_up.sql:33`); if every open bag is already with a rider the call
  answers `already_picked_up` (`0137_admin_assign_skips_picked_up.sql:55`); the audit row names the
  rider and the number of parts (`0137_admin_assign_skips_picked_up.sql:61`).

**31. The admin releases a held order** · admin
- What happens: a flagged customer's order is held before any shop sees it. The admin calls the
  customer, then releases it. The shops' boards show the parts from that moment.
- Call: `admin_held_orders(cursor, size)` to find them
  (`supabase/migrations/0201_admin_held_orders.sql:17`), then `admin_confirm_order(order_id, note)` ·
  `supabase/migrations/0198_admin_confirm_order.sql:32`
- Rule: the note is required because the audit row is the answer to "why was this released"; the call
  is the only writer of `orders.call_confirmed_at` (`0198_admin_confirm_order.sql:51`); it
  auto-accepts only the no-preparation parts, as the system, so a shop with a kitchen still gets its
  accept button (`0198_admin_confirm_order.sql:64`); a released hold cannot be set again
  (`supabase/migrations/0202_a_released_hold_is_not_a_hold.sql:24`).

**32. The admin cancels an order** · admin
- Call: `admin_cancel_order(order_id, reason)` ·
  `supabase/migrations/0313_a_cancel_cannot_take_a_bag_the_rider_holds.sql:151`
- Rule: there is **no window** for the admin, and no vendor lock; the reason is optional and capped
  at 200 characters (`0313_a_cancel_cannot_take_a_bag_the_rider_holds.sql:160`). It refuses
  `past_pickup` while any open part is `picked_up` or `on_the_way`
  (`0313_a_cancel_cannot_take_a_bag_the_rider_holds.sql:181`), because a cancel does not pay the
  rider, does not charge the customer and does not pay the shop, while a refusal does all three.
  One `cancelled` event per open part, the part's lines stamped, the order marked cancelled, and one
  audit row naming the admin (`0313_a_cancel_cannot_take_a_bag_the_rider_holds.sql:192`).

**33. The admin records what happened at the door** · admin
- Call: `admin_record_refusal(part_id, reason_code, note)` ·
  `supabase/migrations/0215_refusal_admin_surfaces.sql:229`, which is a wrapper over
  `order_part_outcome(part_id, 'refused', reason_code, note)` ·
  `supabase/migrations/0214_refusal_outcome_function.sql:11`
- Rule: the part must be at the door. For a delivery that means `picked_up` or `on_the_way`; for a
  pickup it means `ready_for_pickup` (`0214_refusal_outcome_function.sql:90`). One decision per
  part, ever (`0214_refusal_outcome_function.sql:81`). The reason must be one of the ten in the table
  and must allow the actor who is calling (`0214_refusal_outcome_function.sql:77`). The decision row
  is `part_outcomes`, and it is what writes the money (Act 5, step 39).

**34. The admin wipes a customer's debt** · admin
- Call: `admin_waive_customer(customer_id, amount, note)` ·
  `supabase/migrations/0215_refusal_admin_surfaces.sql:193`
- Rule: amount positive and no larger than the balance (`0215_refusal_admin_surfaces.sql:202`); it
  writes one negative adjustment and an audit row. This is the only way out of the
  `place_order:outstanding_debt` refusal at step 19, because `admin_settle` takes riders and vendors
  only.

---

## Act 5 — How it ends, and where the money goes

Five endings exist. Each writes a different set of ledger lines, and one of them writes none at all.

**35. The customer cancels, inside the window** · customer · decision chain
- Call: `cancel_order(order_id, reason)` ·
  `supabase/migrations/0319_the_cancel_window_survives_the_auto_flag.sql:126`
- The four gates, in the order the function checks them:
  1. Is there any part still moving? No part open answers `not_cancellable`
     (`0319_the_cancel_window_survives_the_auto_flag.sql:195`).
  2. Has every open part been accepted by its shop? If yes, the customer is out of time and the call
     answers `vendor_accepted` (`0319_the_cancel_window_survives_the_auto_flag.sql:200`). A part the
     **system** accepted at placement, or a part belonging to a shop on **auto**, does not count as
     the shop answering (`0319_the_cancel_window_survives_the_auto_flag.sql:175`).
  3. Is any bag already picked up or on the way? Yes answers `past_pickup`
     (`0319_the_cancel_window_survives_the_auto_flag.sql:209`).
  4. Has the deadline passed? The window is the earliest `cancellable_until` of the open parts, and
     past it the call answers `window_closed`
     (`0319_the_cancel_window_survives_the_auto_flag.sql:212`).
- Rule: the order row is locked first, so a shop accepting at that instant cannot be cancelled behind
  its back (`0319_the_cancel_window_survives_the_auto_flag.sql:154`). Someone else's order answers
  `order_not_found`, never "not yours", so an id cannot be probed
  (`0319_the_cancel_window_survives_the_auto_flag.sql:145`).

**36. …and what the cancel writes** · system
- One `cancelled` event per open part, recorded as the **system** with the customer's id inside the
  event, because the customer is not a role that may set a status
  (`0319_the_cancel_window_survives_the_auto_flag.sql:223`); every line stamped cancelled
  (`0319_the_cancel_window_survives_the_auto_flag.sql:245`); the order marked cancelled with the
  reason (`0319_the_cancel_window_survives_the_auto_flag.sql:249`); the promo's uses released
  (`supabase/migrations/0040_promo_release.sql:40`).
- No ledger entry is written for a plain cancel. A cancelled part is not a normal final step, so the
  delivery ledger skips it (`supabase/migrations/0060_delivery_ledger_trigger.sql:42`).

**37. The auto-shop exception: a rider was already holding the bag** · system · decision
- What happens: on a shop on auto, the customer's five minutes can outlive the shop's answer and a
  rider's claim. The platform pays the trip rather than leaving the rider with nothing.
- Call: `cancel_order_pays_the_trip(part_id, actor)` ·
  `supabase/migrations/0319_the_cancel_window_survives_the_auto_flag.sql:45`
- Rule: only for a platform part whose rider is already on it, only before pickup, only when the shop
  is on auto, and only once per order (`0319_the_cancel_window_survives_the_auto_flag.sql:233`). The
  customer is charged nothing, so the fee is booked as a **negative** platform row
  (`0319_the_cancel_window_survives_the_auto_flag.sql:93`); the rider still earns the trip and the
  commission is still booked (`0319_the_cancel_window_survives_the_auto_flag.sql:100`).

**38. It is delivered** · rider or shop
- Call: the `delivered` event, which fires `order_events_write_ledger` ·
  `supabase/migrations/0060_delivery_ledger_trigger.sql:25`, which calls `record_delivery_ledger` ·
  `supabase/migrations/0105_rider_split_from_settings.sql:7`
- What is written, per platform delivery part: the shop is owed its food
  (`0105_rider_split_from_settings.sql:51`), the rider owes the cash the customer handed over
  (`0105_rider_split_from_settings.sql:65`), and once per order the rider earns the fee minus
  commission, the platform books that commission, and a platform-funded promo is booked as a cost
  (`0105_rider_split_from_settings.sql:79`).
- Rule: own-rider parts and pickup parts write nothing (`0060_delivery_ledger_trigger.sql:36`). The
  ledger is written in the same transaction as the status, so a delivery that cannot be booked does
  not happen.

**39. It is refused at the door** · rider, admin (or shop, for two reasons)
- What happens: one decision row, and the money follows from it.
- Call: `order_part_outcome(part_id, 'refused', reason_code, note)` ·
  `supabase/migrations/0214_refusal_outcome_function.sql:11`, from the admin console
  (`admin_record_refusal`), or from the rider's app
  (`packages/rider/lib/src/data/supabase_rider_order_actions.dart:48`).
- Who may record which reason is data, not code. The ten reasons and the actors each allows:
  `wrong_item`, `missing_item`, `damaged`, `cold_or_not_as_described`, `late_past_promise`,
  `wrong_address`, `rider_never_arrived` = rider and admin; `changed_mind` and
  `no_answer_at_the_door` = rider, admin and vendor; `theft` = admin only
  (`supabase/migrations/0212_refusal_codes_and_payers.sql:65`).
- The Arabic the customer reads for them, in the same order: صنف غلط، كان فيه صنف ناقص، الأكل كان تالف،
  بارد أو مش زي الوصف، متأخر عن الميعاد، غيّرت رأيك، محدش رد على الباب، العنوان كان غلط، المندوب مجاش
  (`packages/orders/lib/l10n/orders_ar.arb:124`).
- The money: the trigger `part_outcomes_write_money`
  (`supabase/migrations/0213_refusal_outcome_money.sql:334`) calls `record_refusal_ledger`
  (`supabase/migrations/0227_refusal_writer_needs_a_part_at_the_door.sql:31`), which writes:
  - the delivery fee owed by the customer, once per order, with the commission booked to the platform
    (`0227_refusal_writer_needs_a_part_at_the_door.sql:102`);
  - the rider's earning, once per order, as on any delivery
    (`0227_refusal_writer_needs_a_part_at_the_door.sql:133`);
  - the refused food: the shop is credited in full, and the customer is charged it only when the food
    cannot be returned, which is the `needs_preparation` switch
    (`0227_refusal_writer_needs_a_part_at_the_door.sql:203`);
  - nothing at all for a pickup part or an own-rider part
    (`0227_refusal_writer_needs_a_part_at_the_door.sql:63`).
- Who pays is a map with exceptions. The default is the customer; `refusal_payer_rules` can move one
  cost line to the platform or the rider, resolved most-specific-first
  (`supabase/migrations/0212_refusal_codes_and_payers.sql:218`), and the admin edits that map from the
  Refusals screen (`supabase/migrations/0215_refusal_admin_surfaces.sql:130`).
- What the shop sees: the refused part on its board with the reason, the food amount, who paid and
  whether the shop is paid (`supabase/migrations/0217_refusal_display_surfaces.sql:255`).

**40. The flag, and the hold on the next order** · system · decision
- Call: the `refusals` row written by the same decision
  (`supabase/migrations/0214_refusal_outcome_function.sql:141`), and the trigger `update_refusal_flag`
  (`supabase/migrations/0212_refusal_codes_and_payers.sql:267`)
- Rule: it counts **distinct orders**, not refusal rows, inside `refusal_window_days` (90); at
  `refusal_flag_count` (2) the customer is flagged
  (`supabase/migrations/0212_refusal_codes_and_payers.sql:275`). A flagged customer's next order is
  held for the admin's call (step 31).

**41. Proven theft** · admin
- Call: `order_part_outcome(part_id, 'theft', 'theft', note)` ·
  `supabase/migrations/0214_refusal_outcome_function.sql:101`
- Rule: admin only, on a part that ended normally and whose cash the rider is holding
  (`0214_refusal_outcome_function.sql:109`). No status change, because the part is already final.
  The money: the collected cash is reversed and the food is debited against the rider
  (`supabase/migrations/0222_refusal_money_unknown_outcome.sql:36`). A theft never flags a customer
  (`0214_refusal_outcome_function.sql:139`).

**42. The shop reads its own money** · vendor
- Call: `vendor_payouts(vendor, limit, before)` ·
  `supabase/migrations/0321_vendor_payouts_refusals_and_last_payment.sql:25`
- What it answers: the food owed, the refused food as its own line, adjustments, what was already
  settled, the balance, the last payment that went out, and the statement
  (`0321_vendor_payouts_refusals_and_last_payment.sql:30`).
- Rule: it reads the same ledger the admin settles against, so the two numbers cannot disagree
  (`docs/rules-v1.md` section 11.2). There is no commission line, because the platform's income is a
  share of the delivery fee, not a cut of the food.

**43. The admin settles** · admin
- The list: `admin_settlement_accounts('rider' | 'vendor')` ·
  `supabase/migrations/0324_settlement_accounts_reads_figures_once.sql:21`
- One account's entries: `admin_ledger_statement(type, account, limit, before, from, to)` ·
  `supabase/migrations/0139_admin_ledger_statement_day.sql:15`
- Money in: `admin_settle(type, account, amount, note)`, amount positive and no larger than the
  balance · `supabase/migrations/0145_admin_money_audit.sql:14`
- Money out to a rider: `admin_payout(account, amount, 'cash' | 'wallet', note)`, only while the
  balance is negative · `supabase/migrations/0145_admin_money_audit.sql:41`
- Closing a rider's shift: `admin_settle_shift(shift_id, method, note)` ·
  `supabase/migrations/0322_a_settlement_closes_a_shift.sql:90`
- Rule: every one of them takes an advisory lock on the account so two taps cannot both pass the
  balance check (`0145_admin_money_audit.sql:24`), writes one `settlements` row, one `settlement`
  ledger entry as its negation, and one audit row in the same call
  (`0145_admin_money_audit.sql:27`). A shift that is still running is refused
  (`0322_a_settlement_closes_a_shift.sql:111`). Nothing is ever edited; a correction is a new entry.

**44. The trail and the settings** · admin
- The audit page reads one view: `audit_feed`, which is `audit_log` plus `settings_history` in the
  page's shape, admin-only through `security_invoker`
  (`supabase/migrations/0219_audit_feed_order_code.sql:18`).
- Settings: `update_settings(changes)` validates every value against `setting_rules` before it writes
  (`supabase/migrations/0049_admin_settings.sql:105`), and each change lands in `settings_history`
  through `log_settings_change` (`supabase/migrations/0200_settings_history_records_a_change.sql:24`),
  which is what puts a commission change on the same page as an admin's cancel.
- Every action named in this document that touches an order, money, a role, a shop or a setting
  writes its own audit row in the same transaction. A refused call writes nothing, because every one
  of these functions raises before its first insert.

---

## A. Where the repository's documents and its code disagree

These are the places where a document in `docs/` says one thing and `main` does another. The code is
cited first, because the code is what runs.

1. **Refusal is not admin-only any more.** `docs/one-rule-whoever-acts-v1.md` says a rider standing
   at a door has no outcome to record, and that only an admin can record a refusal. Since
   `0212`–`0214`, refusal is one function every actor calls, with the reasons table deciding who may
   pick which, and the rider's app calls it (`supabase/migrations/0214_refusal_outcome_function.sql:60`,
   `packages/rider/lib/src/data/supabase_rider_order_actions.dart:48`).
2. **Waiving a customer's debt is built.** `docs/admin-dashboard-v1.md` lists it as decided and not
   built. `admin_waive_customer` exists (`supabase/migrations/0215_refusal_admin_surfaces.sql:193`)
   and the Refusals screen calls it
   (`web/src/features/admin-refusals/data/supabase-refusals-repository.ts`).
3. **The shop does have a refused list.** `docs/rules-v1.md` section 7.7 says a refused part reaches
   the vendor as a cancelled part with no items. `vendor_board` now returns a `refused` array with
   the reason, the food amount, who paid and whether the shop is paid
   (`supabase/migrations/0217_refusal_display_surfaces.sql:255`).
4. **A shop can be on auto.** No document in `docs/` describes it; `vendors.auto_confirm` exists and
   the console sets it (`supabase/migrations/0315_a_shop_can_confirm_its_own_orders.sql:49`,
   `supabase/migrations/0316_the_console_sets_the_auto_flag.sql:27`), and the customer's cancel window
   was rewritten so the flag cannot close it
   (`supabase/migrations/0319_the_cancel_window_survives_the_auto_flag.sql:126`).
5. **The admin can edit a shop's name, type, delivery mode and auto flag.** `docs/admin-dashboard-v1.md`
   says the screen does not edit these and that no screen calls `admin_update_vendor`. The console
   calls `admin_edit_vendor` instead (`0316_the_console_sets_the_auto_flag.sql:27`).

## B. What is agreed and still missing, on this side

- **A partial cancel of one line.** No function exists; a cancel is the whole order
  (`docs/rules-v1.md` section 6.1, `0319_the_cancel_window_survives_the_auto_flag.sql:126`).
- **The item-runs-out timer.** `unavailable_item_cancel_min` is a setting nothing reads; marking an
  item unavailable only stops it being ordered again (`supabase/migrations/0052_vendor_menu.sql:66`).
  The shop's only exits today are rejecting the part before a rider is on it, or asking the admin.
- **The continue-or-cancel choice after a rejection** (`docs/rules-v1.md` section 6.4).
- **Blocking a customer.** `users.is_blocked` is read by `place_order`
  (`supabase/migrations/0232_order_level_note.sql:93`) and written by nothing.
- **A reason on a shop's rejection.** The action has no reason field
  (`supabase/migrations/0315_a_shop_can_confirm_its_own_orders.sql:220`), so the customer is told the
  part was rejected and nothing more.
- **A shift on every ledger entry.** Settlement reads a shift (`0322`) but entries carry none, so a
  vendor's balance is still all-time.

---

## C. Keeping the map alive

The diagram is drawn from a data file, not by hand.

- `content_vendor_admin.py` holds every step: its number, its lane, its title, the call it makes,
  the one-line note, and the edges around it. Rows are plain lists, so adding a step means adding
  a node and a row, not moving boxes.
- `diagram_lib.py` is the layout engine: lanes, row heights, boxes, diamonds, arrow routing and
  text wrapping. `build.py` runs it and writes the SVG, then the PNG at 2x for a phone.
- `python3 build.py` rebuilds both files. Nothing else moves: the page grows by itself.

The one rule that keeps this useful: a number in the picture is the same number here, and both are
grounded in a call and a `path:line`. When something new is built, add the row, add the numbered
entry with its citation, rebuild. When something changes, edit the entry and the node together;
when something is removed, delete both rather than leaving a box that describes code that no longer
exists.
