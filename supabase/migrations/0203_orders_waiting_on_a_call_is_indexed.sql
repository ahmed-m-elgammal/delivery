-- 0203: the held orders are read by predicate, and nothing indexed it.
--
-- 0201's admin_held_orders and the dispatch tile that counts through it both ask
-- for the same rows: needs_confirmation_call with no call_confirmed_at, newest
-- first. 0202 keeps those two columns in step, so the predicate is stable and can
-- be partial. Without an index the read is a scan of orders ordered by placed_at:
-- cheap while the table is small, linear as it grows, and it runs on every load of
-- a screen an admin keeps open.
--
-- The order matches the read (newest first, id breaking ties), so the plan is an
-- index scan with no sort.

create index if not exists orders_waiting_on_a_call_idx
  on orders (placed_at desc, id desc)
  where needs_confirmation_call and call_confirmed_at is null;

comment on index orders_waiting_on_a_call_idx is
  'Held orders, newest first: the rows admin_held_orders lists and the dispatch tile counts (0203).';
