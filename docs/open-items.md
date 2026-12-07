# Open items after the app build

Ali, 7 Dec 2026: "add them as noted in the repo just it so we will working on them later okay". This is that list: the questions still open and the work that is parked, written down so nothing is lost while the app waits.

One item each. Each one says what the question is, why it is open, and what would settle it. Tick a box when it is answered or done.

Business-rule questions keep their own home: section 0 of `docs/rules-v1.md`, and the "Open questions for Ali" section at the end of `tasks.md`. This file does not move or replace them.

## Questions for Ali

- [ ] **Which steps a rider should hear about.**
  Today a rider's phone rings for one thing: the second bag on an order he is already carrying (0133). Every other step shows on his list when he opens the app. Whether a claim, a ready bag, or a cancel should also reach his phone is a decision nobody has made, and each push spends a rider's attention.
  Settled by: Ali naming the steps a rider should hear, or saying the list is enough.

- [ ] **A tap on a bag push.**
  A tap opens the rider home, where the order is listed, not that one order, because the rider home has no way to open focused on an order. A rider who taps "another bag is ready" is still one tap away from the bag he was told about.
  Settled by: Ali saying a tap should open that order. If yes, it is app work.

- [ ] **The cancel copy on the order screen (review item F4), and whether cancel is offered there at all.**
  The state-by-state review left the cancel card's wording open. F2 already stopped the card showing on a finished order, so what is left is the sentence a customer reads, and the larger question under it: does this screen offer cancel, or does cancel live only in the order's menu.
  Settled by: Ali reading the sentence and saying whether the screen keeps a cancel control.

- [ ] **A vendor rejecting a part the system accepted.**
  A part whose products all need no preparation is accepted at placement, by the system, so a rider can be sent at once (0119). `vendor_order_action` allows accept or reject only while a part is at `placed` (0058), so once the system has accepted, the vendor cannot reject it, not even before a rider is assigned. If the kitchen has run out, the vendor's route today is to mark the items unavailable.
  Settled by: Ali saying whether a vendor may reject an auto-accepted part before a rider takes it, and what the customer sees if they do.

- [ ] **Cancelled orders in the admin counts.**
  The vendors list's "Orders today" counts every order placed today that has a part at that vendor, cancelled or not (0138). The rider figures on the admin dashboard raise the same question.
  Settled by: Ali saying whether a cancelled order counts in those numbers, and if it does not, which figures change.

## Parked work

- [ ] **Vendor renaming, re-categorising and archiving a menu item.**
  The database side is in (0116): a rename, a move to another category, and an archive all go through the same approval queue as a price change, with tests. No vendor screen proposes one yet, so a vendor still cannot ask for it.
  No decision needed. It is a screen to build.

## To report to Ali

- [ ] **The measured performance numbers.**
  Measured, not yet told to him:
  - rider orders list: 186ms to 14ms
  - admin orders page: 102ms to 10ms
  - dispatch rider picker: 239ms to 24ms
  - perf check: 40 polls in 112ms, against a 1500ms budget

  Settled by: sending them and hearing whether any screen needs another look.

## Play release blockers

- [ ] **Two more testers.**
  10 of the 12 testers Play needs are opted in, so the closed-test clock has not started.
  Settled by: two more people joining the test.

- [ ] **The privacy and deletion pages name an address with no mailbox.**
  `privacy@marketak.com` is the contact in `packages/legal/assets/legal/privacy.en.md` and `privacy.ar.md`, and there is no mail server behind it, so a store reviewer or a user writing there gets nothing back.
  Settled by: a real mailbox or a real address, then both files updated in both languages.

- [ ] **The approved Arabic for the translate route has no screen.**
  `TRANSLATE_ROUTE` is `"off"` in `workers/menu-photos/wrangler.toml`. Ali approved the Arabic for the menu reader's messages on 6 Dec, but the app has no screen that shows a translated menu, so turning the route on would produce text with nowhere to live.
  Settled by: the screen, or Ali saying where a translation should appear. Then the route can be turned on.
