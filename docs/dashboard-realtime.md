# Dashboard: how the vendor screens stay live within the Supabase limits

Ali's constraint (3 Dec 2026, Telegram 52847765): the dashboards must respect
the Supabase plan limits. Live updates come from Realtime subscriptions, not
polling; log and audit views are paginated and filtered on the server; queries
and payloads stay small.

## Shape of the code

`web/src/features/orders/` follows the same split as the Flutter feature
modules (AGENTS.md rule 1):

- `domain/` - `types.ts` (the slim DTOs a card renders), `history.ts` (a day
  and its reconcile) and `orders-repository.ts` (the seam: `loadBoard`,
  `subscribe`, `accept`, `reject`, `markReady`, `advance`, `history`).
- `data/` - the fixture implementation used for the screens-first build.
- `presentation/` - one hook for the screen (`useOrdersBoard`), one shared
  ticker (`useNow`) and the alert chime; components only render state.

Swapping the fixtures for Supabase is a change in `data/` plus the one line in
the composition root that exports `ordersRepository`.

## Rules the implementation follows

1. **One snapshot, then events.** `loadBoard` runs once when the board opens.
   After that the screen only reacts to Realtime events; there is no
   `setInterval` fetch anywhere.
2. **One channel per vendor.** The subscription is scoped to the vendor and
   branch, so Postgres changes for other vendors never reach this client.
3. **Small payloads.** The board view returns only the columns a card draws:
   order number, status, lines (name AR/EN + quantity), item count, total in
   piasters, area, the accept deadline, accepted time, prep minutes and the
   rider name. No catalog rows, no customer profile, no history.
4. **Countdowns are derived, not fetched.** The server supplies
   `accept_deadline_at`; the browser ticks locally from that timestamp.
5. **Mutations are one call each.** `accept`, `reject`, `markReady` and the
   vendor's own steps (`advance`) are
   `rpc()` calls that write the status event on the server, and the change comes
   back through Realtime. The build has no optimistic update yet: the screen
   disables the action while the call is in flight and applies the server's
   answer. Optimistic updates are a later decision, not something the current
   code does.
6. **History is one call per day.** `history(day)` asks
   `vendor_order_history` for one Cairo calendar day and gets the rows and the
   reconcile together, so the screen never reads a whole table or pages
   through the day. Older days are read by asking for that day.
7. **Realtime only where it is needed.** The vendor board and the admin live
   board subscribe; lists, reports and settings read once per view.

## Not built yet

- Auth and role scoping (tasks.md 4.1): the login screen is a fixture form.
- The Supabase repository, the RPCs and the board view itself.
- The push notification channel next to the sound alert (tasks.md 4.2, 4.10).
