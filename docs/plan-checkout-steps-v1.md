# Checkout in three steps: cart, address, payment (with the confirm on it)

Written 28 December 2026 against `main` at commit `1b39310`, by reading `packages/cart`,
`packages/orders`, `packages/shared_ui` and the customer wiring in `app/lib/features/customer`.
Nothing here is built and nothing is changed. Every claim about what the app does today names
the file it comes from, so you can check it.

**Your decision, in your words:** "three steps 4 steps even if it's 10000 steps why we need
confirmation that a user when decide to buy he sure about it". A refused bag at the door or a
cancel after the rider has set off costs you a rider trip and wasted food, so making the
customer look twice before the order goes in is worth two extra taps.

**And the shape you settled after that:** payment is the confirmation. Three steps, not four.
The third step carries the confirm.

---

# The short version

- **Three steps over one checkout:** cart, address, payment. The third one ends with the
  button that places the order, and the button already says "Confirm order" in both languages
  (`placeOrder` in `packages/cart/lib/l10n/cart_en.arb` / `cart_ar.arb`).
- **One state, one route, three bodies.** The state does not move; only what is drawn under the
  step strip changes. The step index lives in a new `CheckoutSteps` object beside the ones that
  already exist, because `CartViewModel` is at 348 lines against the 350-line cap in
  `AGENTS.md` rule 4 and cannot take another responsibility.
- **Three things must not reset: the applied promo, the chosen time, and the checkout key.**
  Today one of the three is protected. The time is saved with the cart; the promo and the key
  live in memory only. Both have to be saved with the cart as part of this work, and the key has
  to be written *before* the request goes out, or the extra steps make a real problem worse.
- **What moves:** the lines leave the summary sheet and become step 1. The address picker sheet
  becomes step 2, and step 2 also shows the door details the rider needs. Step 3 is cash, the
  code, the numbers, the promise and the button.
- **Multi-vendor changes nothing.** One address, one payment, one fee, one order with a part per
  shop. The split is the server's, as it is today.
- **Where I think this is a mistake:** three items in Part 9. The biggest one: the extra taps are
  not what stops a refused bag. The address accuracy and the cash line are. I would not let this
  change ship as "the refusal fix".

Three decisions are yours, at the end of Part 9.

---

# Part 1: What the checkout is today

One screen, one route, one view model. It is titled "Checkout" and it is everything at once:

| What | Where it lives | What it does |
| --- | --- | --- |
| The screen | `packages/cart/lib/src/presentation/cart_screen.dart` (308 lines) | Opens from the cart icon through `HomeCartOpener.open` (`app/lib/features/customer/home_cart_opener.dart:53`), after the guest gate sends a guest to sign in |
| The state | `cart_view_model.dart` (348 lines) | Owns the cart, the quote, the promo, the note, the time, the address pick, the placement |
| The lines | `widgets/order_summary_sheet.dart`, opened by the info button on `widgets/order_summary_card.dart` | A bottom sheet with the steppers; the screen itself never lists the items |
| The address | `checkout_address_view_model.dart` (119 lines) + `widgets/deliver_to_card.dart` + `widgets/address_picker_sheet.dart` + `address_screen.dart` (326 lines) | The card shows the chosen line and a Change link; Change opens a sheet; "add new" opens the address form, which saves and pops back |
| The time | `checkout_scheduling.dart` + `checkout_schedule.dart` + `widgets/schedule_choice.dart` | "Now or a time", with the slots the server offers; the chosen time is saved with the cart |
| The promo | `cart_promo.dart` + `cart_promo_flow.dart` + `widgets/promo_code_card.dart` | The server prices the code; the discount is its number, never the app's |
| The note | `checkout_note.dart` + `widgets/special_request_row.dart` | One order-level note, sent as `place_order`'s `p_note` |
| Delivery or pickup | `_fulfilment` in the view model, chips in `widgets/fulfilment_choice.dart` | Pickup is refused above one vendor, with the reason drawn under the chips |
| The money | `cart_quote_reader.dart` into `checkout_summary.dart` | One `quote_cart` call gives items, fee, total and every line price. The app makes exactly one subtraction: total minus the code's discount |
| The button | `widgets/checkout_bar.dart` + `widgets/checkout_actions.dart` | Sticky, carries the total, disables itself while the price is unknown, shows the refusal above itself in a live region |
| The placement | `cart_placer.dart` (`CheckoutPlacement`) | The guards (empty, refreshing, reading a price, no total), then `placeOrder`, then the menu re-read a refusal may need |
| The key | `packages/orders/lib/src/domain/checkout_key.dart` | One UUID per attempt, reused for retries, reset when the cart changes |
| The refusal text | `checkout_failure_text.dart` | Every backend code said in the customer's language, plus which codes move the menu and which clear the promo |

**What is not there today, and this plan adds:**

- No step state of any kind, and no `PopScope` anywhere in checkout (the app's only one is the
  rider's order screen, `packages/rider/lib/src/presentation/rider_order_screen.dart:219`).
- No saved promo: `CartPromo` keeps the applied code in memory, so an app kill loses it.
- No saved checkout key: `CheckoutKey` is a field on the view model, so an app kill between the
  request and the reply loses the key and the retry can place a second order.
- No door details at checkout: the floor, flat, landmark and rider note are typed on the address
  screen, stored on the address (`0156`), and drawn nowhere in the checkout flow.

---

# Part 2: Three steps over one state

## Where the state lives

One object, `CheckoutSteps`, in `packages/cart/lib/src/presentation/checkout_steps.dart`. It is
built by `CartViewModel` in its constructor and exposed through it, the same way
`CheckoutScheduling`, `CartClear` and `CheckoutPromoFlow` already are. It owns:

- the current step (an enum: `cart`, `address`, `payment`);
- the furthest step the customer has reached, which is what decides what the strip lets them tap;
- validity for each step, asked of the state that already exists rather than copied into it:
  - cart: `parts.isNotEmpty`;
  - address: pickup and `pickupAvailable`, or a `selectedAddress`;
  - payment: `quote != null && !quoteFailed && !placing`.
- `next()`, `back()`, and `goTo(step)` (refused for anything past the furthest reached).

It notifies through the view model's `onChanged`, so the screen's single `AnimatedBuilder`
redraws, exactly as it does today.

**Why not in `CartViewModel` itself:** the file is 348 lines and the cap is 350. Adding the step
state there means either breaking the cap or moving something out. I would move `placeOrder`
(19 lines, `cart_view_model.dart:329-347`) into `CheckoutPlacement` as one method that builds the
order and places it, which also puts the "what gets sent" in the one file that already documents
it.

**Why not four view models, one per screen:** they would have to share the quote, the promo, the
key and the placement through a parent anyway, which is the same object with more ways to get out
of step. The repo's own rule is one ViewModel per screen (`AGENTS.md` rule 1), and this is one
screen.

## How it survives navigation

**One route.** `CartScreen` stays the one route the cart icon pushes. The three steps are three
bodies under one `Scaffold`, switched on `viewModel.step`. Nothing is pushed for a step change,
so nothing can be re-created, re-quoted or re-read by accident, and there is one place where the
promo, the time and the key live.

**Back.** Three ways in, one behaviour:

- the app bar's back arrow: on step 1 it pops the route (as today); on steps 2 and 3 it goes back
  one step;
- a tap on an earlier step in the strip;
- the Android back gesture, through `PopScope(canPop: step == cart, onPopInvokedWithResult: ...)`
  which calls `back()` when it can. `canPop` is what keeps the gesture from leaving checkout when
  the customer is on step 3. This is the one place the plan touches platform behaviour, and it
  has a precedent in the repo.

**Scroll.** Each step keeps its own scroll position while the customer moves between steps in one
visit, and starts at the top the first time it is opened. A step that reopened at the bottom
would hide the thing that step is about.

**The strip.** Hidden on the empty cart and on the placed order, which are not steps.

## How it survives an app kill

The app can be killed at any point: Android reclaims it while the customer is answering a phone
call at the door. What comes back is what the device saved, so the plan is explicit about what
that is:

| Thing | Today | After |
| --- | --- | --- |
| The lines | Saved (`PersistentCartRepository`, `shared_preferences` key `cart_lines`, identity and quantity only, prices re-read from the live menu) | Unchanged |
| The chosen time | Saved with the lines (`saveSlot` / `savedSlot`), judged against the clock on restore, dropped and said out loud if it has gone | Unchanged |
| The applied promo | **In memory only. Lost on a kill** | Saved with the cart, as the code only, never the discount |
| The checkout key | **In memory only. Lost on a kill** | Saved with the cart, written before the request goes out |
| The address pick | Not saved. On restore the default address is picked (`_keepOrDefault`) | Unchanged, and that is why the step index is not saved either (below) |
| The step the customer was on | n/a | **Not saved.** A relaunch lands on step 1 with everything intact |

Landing on step 1 after a kill is deliberate. The alternative, reopening on the payment step with
a fresh quote and a default address, would put a Confirm button in front of a customer who never
saw which address the order is going to. Landing on step 1 costs one tap and shows them.

## The three things that must not reset

### 1. The applied promo

**Today:** `CartPromo` holds `PromoPrice? _applied` in memory (`cart_promo.dart`). The code is
priced by the server against the lines and the fee, and the discount is the server's number. An
app kill loses the code, and the customer pays full price unless they notice the discount line
has gone.

**After:** the applied *code* is saved with the cart, and nothing else about it. On restore the
code is handed to `CartPromoFlow` as a pending code, and the existing mechanism prices it when
the first quote lands (`cart_promo_flow.dart`, `_pending` + `onQuote()`). Three consequences,
all of them wanted:

- the discount the customer sees after a restart is a fresh server price, not a stale number;
- a code the cart no longer qualifies for comes back rejected, with the cart intact and the
  rejection visible on the payment step, which is where the code lives now;
- the code dies with the cart, exactly as it does today: `CartClear` already clears it on empty,
  on placed and on a clear.

Never save the discount amount. A number saved on the device and re-shown after a restart is a
number the server may no longer agree to.

### 2. The chosen time

**Today, and kept:** `CheckoutScheduling` writes the slot beside the lines
(`CartRepository.saveSlot`), and `CheckoutSchedule.restore` judges it against the clock with the
same rule a tap gets, dropping a time that has gone and saying so (`droppedOnRestore`). The 27
Dec work already paid for this, and the test that would catch a regression exists:
`packages/cart/test/cart_slot_restore_test.dart`.

**What this plan adds to it:** nothing about the storage. One thing about the flow. With the
time now chosen on the address step, a customer who goes back to the cart, changes a quantity
and returns must find the time still chosen and re-validated against the server's slots, not
silently kept after the bag changed under it. `CheckoutSchedule._keepOrMove` already moves a
time that dropped out and says so, so the step only has to call `load` when it opens.

### 3. The checkout key

**Today:** `CheckoutKey` is a field on the view model; the key is made on first read and reset
whenever the cart changes (`cart_view_model.dart:157`). The server keys `order_requests` by
`(customer_id, idempotency_key)` (`supabase/migrations/0108_checkout_idempotency_key.sql`), so a
retry with the same key returns the order the first call placed, and `SupabaseOrdersRepository`
then reads that order back and shows it (`supabase_orders_repository.dart:44-72`). The whole
protection is worthless if the key is in memory and the process dies.

**After:** the key is saved with the cart and written *before* the request is sent, not after it
returns:

1. on the first place attempt, `CheckoutSteps` asks the key object to begin an attempt, which
   creates the key if there is none, saves it, and only then returns it;
2. the placement sends it;
3. the key is cleared (saved as null) when an order lands, when the cart changes, and when the
   customer clears the cart. All three already happen in the code; only the saving is new.

The failure this fixes is specific and expensive: the request lands, the reply is lost to a
dropped connection or a kill, the customer reopens the app, the cart is still there, and a tap on
Confirm sends a second order for the same food. With the key saved, the second tap returns the
first order and the success state shows it.

Two details that must not be got wrong:

- the key must survive a quote that re-writes the same prices onto the cart. `applyQuotedPrices`
  writes to `parts`, which is what triggers the reset listener. It only writes when a price
  actually moved, so today the key survives an ordinary re-price, and the test below pins that.
- the key must be a real key, not a shortened one: the server refuses one longer than 100
  characters (`0108`), and the existing generator is a 36-character UUID. Saving and restoring it
  must round-trip that string unchanged.

---

# Part 3: What moves to which step

Every element on the screen today has a home after this. Nothing is dropped except the summary
sheet, which the cart step replaces.

## Step 1: Cart

What the customer is buying, and anything the shop should know.

- The lines, per shop, with the stepper. This is the summary sheet's content, moved into the
  screen. One shop per block, the shop's name over its lines. The row widget for this already
  exists and has no caller today: `widgets/cart_line_tile.dart` draws the photo, the name, the
  options, the unit price, the stepper and the line total, so step 1 gives it its first call site
  instead of inventing a row.
- The order summary card: item count, items, delivery, discount if any, total. The numbers are
  the quote for the address currently selected, which is the default one until step 2. The plan
  says so in Part 9.
- Clear all (existing `ClearCartButton`, with its confirm).
- The special request row: "Special request (optional)" with its hint, and the sheet that edits
  it. It sits with the items because it is about the food.
- Add more items, which pops the checkout as it does today.
- Sticky bar: **Continue**.

**Why not empty:** it is the cart. It is the one step that is already full today.

## Step 2: Address

Where it goes, and when.

- Delivery or pickup chips (existing `FulfilmentChoice`). Pickup stays disabled above one vendor,
  with the reason under it.
- The saved addresses as a list, not a sheet: one row per address, the label, the line, and the
  default marked. This is the `address_picker_sheet.dart` content moved into the step. Picking a
  row re-prices the quote and the code, which the view model already does
  (`_onAddressChanged` -> `_readQuote` + `_repricePromo`).
- **The door details of the chosen address, read-only**: floor, flat, landmark and the note for
  the rider, plus the service-area line. Today these are typed at save and never shown again in
  the checkout, and they are what the rider needs to find the door. This is the cheapest real
  improvement in the plan.
- Add a delivery address: the existing `AddressScreen` through `openAddressScreen`, which saves
  and returns the address, and the checkout adopts it (`addressSaved`).
- The schedule row: "When?" with now or a time, and the server's slots behind it.
- Sticky bar: **Continue**, disabled with `addressNeedOne` ("Add a delivery address to place the
  order.") when there is no address to deliver to.

**Why not empty when the customer already has an address:** because it is not a picker alone. It
is the address, the door details, the time and the delivery-or-pickup choice, which is four
decisions even when the address itself is one tap.

**Known gap, not fixed here:** a saved address can be set as default or deleted from the profile,
but not edited (`packages/profile/lib/src/domain/address_repository.dart` has `setDefault` and
`delete`). A customer with a wrong floor fixes it by adding a new address. Editing a saved
address is its own task and I am not smuggling it into this one.

## Step 3: Payment, and the confirm

What the customer is paying, how, and the one button that places the order. This step is the
confirm, so it must show the thing being confirmed, not only the way it is paid.

In this order, top to bottom:

1. **The recap.** The address this order goes to (line, label, door details) and the time ("As
   soon as possible" or the chosen slot), both tappable back to step 2. This is what the customer
   is agreeing to and it must be on the screen with the button, not one step behind it.
2. **Payment method.** The existing `PaymentMethodSection`: "Cash on delivery" and "Pay the rider
   when it arrives" (or "Cash at the branch" for pickup), the selected radio, and the cash-only
   note.
3. **Promo code.** The existing `PromoCodeCard`, with the applied code and its discount line, or
   the field.
4. **The numbers.** The count in the title ("Order summary (4 items)"), then items, delivery,
   discount, total, from `CheckoutSummary`. These are the numbers `place_order` will charge.
5. **The promise.** "Cancel free until the shop accepts" (existing `CancelWindowNote`).
6. **The sticky bar: `Confirm order · 310.00 EGP`**, and above it, when there is one, the
   refusal line in its live region.

**Why this is not an empty step even when cash is the only method:** it carries the recap, the
code, the numbers and the promise, and the button. If it were only "Cash on delivery" and a
button, merging the confirm into it would have bought nothing, and the plan would be wrong.

**The bag is not repeated here.** The customer saw the lines on step 1 and the count and the
total here. Repeating the lines would make this step a second cart and the button would sit below
a screen of scrolling.

---

# Part 4: Multi-vendor: one address, one payment, nothing else changes

A cart with three shops is one order with one part per shop. That is the server's shape
(`place_order` writes `orders` and `order_parts`; the fee uplift per added vendor is a setting),
and this plan does not touch it.

- **One address.** `PlaceOrderRequest.addressId` is one id, and `quote_cart` is priced for it
  (`cart_quote_reader.read(parts, fulfilment, addressId:)`). Step 2 picks one address for the
  whole order and says so in its title. There is no per-shop address anywhere in the schema and
  none is invented here.
- **One payment.** `orders.payment_method` is one value and cash on delivery is the only one.
  Step 3 is one cash line for the whole order.
- **One fee, one total.** The fee is `quote_cart`'s number, already carrying the multi-vendor
  uplift, and the total is the quote minus the code. The app still makes that one subtraction and
  nothing else.
- **The split is the server's.** What each shop is owed, and what the rider collects, is computed
  at placement from the parts. Nothing in this plan reads it, shows it or changes it.
- **Step 1 groups the lines by shop** because `CheckoutLineView` already carries `vendorId`, and
  a customer buying from two shops should see two blocks. Grouping is display only.
- **Pickup is still refused above one vendor** (`pickupAvailableFor`, `pickup_one_vendor`), and
  step 2 shows the reason on the disabled chip instead of letting the server refuse at the last
  tap.

The one line for the PR: **what the customer sees changes; what the order is, what it costs and
who gets paid does not.**

---

# Part 5: The strip, Arabic, and back

## Reuse, do not rebuild

`packages/shared_ui/lib/src/widgets/app_step_tracker.dart` already draws exactly this: markers
with their words under them, a check for a step behind, a dot for the step in hand, a plain ring
for a step ahead, a hairline connector, and it follows `Directionality` so Arabic runs right to
left with no `left`/`right` anywhere. It already handles the narrow-phone case where a word is
wider than its column, capping the text scale instead of cutting a word in half.

Per `AGENTS.md` rule 3 it gets **extended, not copied**: two optional parameters, an
`onStepTap(int)` and a `reachable` count (or set) of steps that may be tapped. With both absent it
behaves exactly as it does today, so the order tracking screen is untouched.

## Arabic

The strip is `Row` order under `Directionality`, so step 1 sits on the right in Arabic and the
connector runs leftwards. Nothing else is needed and nothing may be added: no `left`, no `right`,
no reversed list. The labels are new localization keys in both ARBs in the same commit:

| Key | English | Arabic |
| --- | --- | --- |
| `stepCart` | Cart | السلة |
| `stepAddress` | Address | العنوان |
| `stepPayment` | Payment | الدفع |
| `stepContinue` | Continue | كمّل |

The Arabic words are already the app's words elsewhere ("السلة" in `catalog_ar.arb` and
`cart_ar.arb`, "طريقة الدفع" in `cart_ar.arb`), which is why I picked them. The final Arabic copy
is yours to approve, and the frames show it in place.

The screen title stays `checkoutTitle` ("Checkout" / "إتمام الطلب").

## What the strip does when a step is not yet valid

- A step **ahead of the furthest reached** draws as a plain ring and is **not tappable**. The
  ring is the statement; there is no toast, no dialog, no shake. A control that looks dead and
  explains itself when tapped is worse than one that looks ahead of you.
- A step **behind or equal to the furthest reached** is tappable. That includes the current step,
  which does nothing.
- The **Continue** button is what actually gates the flow, and when it is disabled the reason is
  a line above it in the bar, in words: `addressNeedOne` on step 2, `pricingWaiting` or
  `pricingFailed` on step 3. A disabled button with no reason is a dead end, and the app already
  avoids that today (`CheckoutActions`).

## Back

| Gesture | On step 1 | On steps 2 and 3 |
| --- | --- | --- |
| App bar back arrow | Pops the checkout, back to the home | Goes back one step |
| Tap an earlier step | n/a | Goes to that step |
| Android back gesture | Pops the checkout | Goes back one step (`PopScope`) |
| iOS edge swipe | Pops the checkout (platform transition is kept on iOS by `AppPageRoute`) | Goes back one step |

One deliberate exception: **while `place_order` is on the wire, back does nothing.** The order
may already exist on the server, and a screen that leaves while the reply is landing is how a
customer ends up not knowing whether they ordered. The bar shows the button in its loading state
and the guards in `CheckoutPlacement.checkout` already refuse a second tap.

---

# Part 6: The empty cart and the failures

## The cart empties mid-flow

Two ways it happens: the customer removes the last line on step 1, or a re-read of the live menu
drops the last line while they are on step 2 or 3 (a sold-out item, a shop that closed).

- The step index clamps to step 1 and the strip disappears.
- The body becomes the existing empty state ("Your cart is empty" + Browse vendors), which is
  what the screen draws today when `isEmpty` is true.
- The sticky bar disappears with it.
- The key is reset and the promo is dropped, which already happens on a cart change
  (`_onCartChanged`, `CartClear`).
- If it happened while they were on step 3, they do not get a payment screen over an empty bag:
  they get the empty cart and one way out.

## A price read fails on the payment step

`CartQuoteReader` sets the quote to null on a failure, on purpose, so there is no number to show.
On step 3 that means:

- the numbers card shows the failure state it already has ("We couldn't price your order. Check
  your connection and try again." + Try again), not a total;
- **Confirm order is disabled** while the quote is missing or being read (`CheckoutActions`
  already does this);
- the step stays valid enough to stand on, so the customer can retry without being thrown back.

The customer can reach step 3 with a failed quote (the address step's Continue is not gated on a
price). That is deliberate: the retry belongs where the numbers are.

## A place-order refusal lands on the payment step

The message appears above the button, in the live region that already exists, and the step does
not change by itself. What happens next depends on the code, and every branch already has its
mapping in `checkout_failure_text.dart`:

| Refusal | What the customer sees | Where they go |
| --- | --- | --- |
| `place_order:promo_*` | The code's own line, and the discount is gone (the order was rolled back) | Stay on step 3, with the promo field in front of them |
| `place_order:item_unavailable`, `item_not_found`, `options_invalid`, `option_unavailable`, `weight_item_not_supported` | The line, then the menu is re-read (`checkoutFailureMovesMenu`) | Sent back to step 1, with the existing "your cart changed" line |
| `place_order:vendor_closed`, `vendor_busy`, `vendor_unavailable` | The line | Stay on step 3; nothing to fix by going back |
| `place_order:slot_full`, `slot_too_soon`, `slot_too_far` | The line, and the slots are read again | Sent back to step 2, where the time is |
| `place_order:no_address`, `profile_incomplete` | The line, and the existing gate opens (`needsAddress`, `needsProfile`) | The address form or the profile gate |
| Anything else, including a failure that never reached the server | `orderPlaceFailed` | Stay on step 3 |

The key is **kept** across a refusal, because a retry of the same attempt must land on the same
order if the first one actually landed. It is reset when the cart changes, which is the existing
rule.

---

# Part 7: What the tests must cover

## Unit tests, no widgets

- `checkout_steps_test.dart` (new): a step cannot be entered past the furthest reached; Continue
  is refused while the step is invalid; back from step 3 is step 2; emptying the cart clamps to
  step 1; entering the payment step does not change the quote, the promo or the key.
- **The promo protection** (`cart_promo_restore_test.dart`, new): a saved code comes back and is
  priced by the first quote; a code the server now refuses comes back rejected with the cart
  intact; a code is not carried to the next cart after a placed order; **a fresh view model over
  a store with a code shows the discount** (this is the one that fails on today's code).
- **The key protection** (`cart_checkout_key_restore_test.dart`, new): a key written before the
  request is the key the retry sends, across a new view model; a changed cart gets a new key; a
  quote that re-writes the same prices does not reset it; a placed order clears it; the saved key
  round-trips unchanged (36 characters, still under the server's 100).
- **The time protection**: the existing `cart_slot_restore_test.dart` must keep passing, plus one
  new case: a time chosen on step 2 survives a round trip to step 1 and back, re-validated.

## Widget and golden tests

- Every existing cart golden is regenerated (`packages/cart/test/goldens/`, 61 files)
  and every one is looked at in both languages before it is accepted. A golden regenerated
  without looking is how a layout bug gets blessed.
- New goldens, each in English and Arabic, at a 390-wide phone and at the tablet width: step 1,
  step 2 with two saved addresses, step 2 with none, step 3, step 3 with a refusal, and the strip
  at each of the three positions.
- The strip in Arabic: the first step is on the right, and the connectors run leftwards. A test
  that reads the painted positions, not only the widget order.
- A step ahead is not tappable: a tap on step 3 from step 1 changes nothing.
- Step 3 shows the recap, the cash line, the total and exactly one primary action.
- `cart_test_pump.dart` gains a step argument, so every preview can be pumped at any step.

## What the tests cannot cover, and what does

`e2e/` is Playwright against the two web dashboards and the server functions
(`e2e/tests/*.spec.ts`). Nothing there drives the phone app, so none of this flow is covered by
e2e today. The protection is unit and widget tests plus the goldens. If you want the flow covered
end to end, that is a separate piece of work (an integration test lane for the app) and it should
be its own task, not a silent gap.

---

# Part 8: The build, in order

Each step is a PR that leaves the app working, and each screen PR carries rendered screenshots in
both languages for you before the next one starts (`AGENTS.md`, Telegram 52201666). The three
drawings attached to this plan are the shape the first PR has to match.

1. **The frame and the state** (one PR). `CheckoutSteps`, the extended `AppStepTracker`, the
   `PopScope`, one route with three bodies, and the existing sections moved into the step they
   now belong to. No new behaviour beyond the step gating. Screenshots: three steps, both
   languages.
2. **The three protections** (one PR). The promo and the key saved with the cart, the key written
   before the request, the restore path, and the three unit test files above. This is the PR that
   must not be rushed; it is the one that stops a double order and a lost discount.
3. **The refusals and the edges** (one PR). The routing table in Part 6, the empty-cart clamp, the
   failed-price state on step 3, and their tests.
4. **The copy and the goldens** (one PR). The new keys in both ARBs, the Arabic review, every
   golden regenerated and inspected, the tablet pass.

Docs to update in the same series, per `AGENTS.md`:

- `docs/spec-v3.1.md`, customer flow: the checkout is three steps, and why.
- `docs/decisions-log.md`: your decision with your words and the date.
- `tasks.md`: 5.10 ("one-screen checkout") and 1.11 ("checkout") are rewritten, not quietly left
  ticked against a screen that no longer exists, and the four PRs above become items.
- `docs/open-items.md`: nothing here closes an open item, but item 12 (the cart adds up the total
  itself) is worth a line, because this plan leans on `CheckoutSummary` for the numbers on step 3.

---

# Part 9: Where I think this is a mistake

Said plainly, as you asked.

**1. The extra steps are not what stops a refused bag.** A customer who was going to refuse at
the door still refuses at the door. What stops it is the address being right (the door details on
step 2, which is the part of this plan I would defend hardest) and the customer knowing they will
hand over cash for a number they have seen. If this change is presented as the fix for refusals,
it will be judged by a number it cannot move, and it will look like it failed.

**2. Two extra taps cost orders.** This is a cash-on-delivery app with a small basket, often
bought on a phone on a slow connection, sometimes by a customer who is hungry and in a hurry.
Every step is a place to leave. I think this is worth it for the refusal economics you named, but
it is a real cost and it should be measured, not assumed: count carts that reach step 3 and do
not place, before and after, and watch the orders per day in the first week. If the drop is
bigger than the refusals it saves, the answer is to cut a step, not to add one.

**3. A merged confirm is weaker than a separate one.** A step whose only job is "read this before
you pay" is the strongest version of what you asked for. Merging it into payment works only if
step 3 really carries the recap, the address and the time next to the button. If step 3 ends up
as "cash on delivery, total, Confirm", the change buys the friction and none of the looking
twice. I would hold the design to that: the recap is not optional.

**One smaller one:** showing a delivery fee on step 1, before the address is chosen, is a number
that can change at step 2. The alternative is to hide the fee until step 2 and show only the items
on step 1, which makes the cart look cheaper than it is until later. I chose the first, with the
final numbers repeated on step 3, but it is a fair argument either way.

## The decisions that are yours

1. **The lines on step 1.** I moved the item list out of the summary sheet and into the step.
   That is the change that makes step 1 worth being a step. Say no and step 1 is a summary card
   with a Continue button, which is thin.
2. **The special request on step 1, with the items.** The alternative is step 3, with the code and
   the cash. It is one row; it can move.
3. **The recap on step 3.** The plan makes it mandatory. If you would rather step 3 be short and
   the recap live only on the steps before it, say so now, because that is the difference between
   a confirm and a payment screen.

---

# Appendix: what I read, and what I could not check

**Read, in this repo, at `1b39310`:** `packages/cart/lib` (screen, view model, `checkout_steps`'
neighbours, all widgets, the address screen and its view model, the schedule, the promo, the
placement, the failure text), `packages/cart/test` (the key, slot, clear and preview tests),
`packages/orders/lib/src/domain` (`checkout_key`, `order_placement`, `address_book`),
`packages/orders/lib/src/data/supabase_orders_repository.dart`,
`packages/catalog/lib/src/data/persistent_cart_repository.dart`,
`packages/shared_ui/lib/src/widgets/app_step_tracker.dart` and the card, button, chip and app bar
it draws beside, `packages/core/lib/src/theme/app_theme.dart` and `docs/design/tokens.json`,
`app/lib/features/customer/home_cart_opener.dart`, `app/lib/features/checkout/pending_promo.dart`,
`supabase/migrations/0108_checkout_idempotency_key.sql`, `docs/spec-v3.1.md`, `tasks.md`,
`docs/open-items.md`, and the admin console plan for the shape of a plan in this repo.

**Drawn:** three frames attached with this plan, one per step, English and Arabic side by side,
390 by 880 logical points, built from the tokens in `app_theme.dart` and the copy in the cart ARBs.
They show what the code will do, not what it does today.

**Could not check:** the running app on a device (there is no device here and the app was not
built), so the drawings are drawings: they follow the code's layout and copy, they are not
screenshots. The Arabic copy in them is the app's existing strings where a string exists and my
suggested words where a key is new. Nothing about the real fee, the real shops or the real totals
is invented: the numbers in the drawings are the shape the app prints, not a real order.
