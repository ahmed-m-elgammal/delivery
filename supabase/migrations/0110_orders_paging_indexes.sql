-- 0110: the admin order list pages on (placed_at, id), and nothing indexed it.
--
-- admin_orders_page (0053) walks orders newest-first with a keyset cursor
-- 'placed_at|id', and admin_open_orders walks the same table oldest-first.
-- The only orders indexes before this file were (customer_id, placed_at desc),
-- (derived_status), (scheduled_for) and (promo_id), so an unfiltered page was a
-- sequential scan plus a top-N sort of every order: 300,000 rows sorted to
-- return 20, measured at 76 ms on a 300k-order database.
--
-- Two indexes, one per shape the dashboard asks for:
--   orders_placed_idx         the unfiltered page and the board's oldest-first
--                             walk, both ordered by (placed_at, id)
--   orders_status_placed_idx  a page filtered to one status, which is how the
--                             Orders tabs read it, with the cursor columns
--                             trailing so the filter and the order both come
--                             from the index.
-- No behaviour changes: same rows, same order, same cursor.
create index orders_placed_idx on orders (placed_at desc, id desc);
create index orders_status_placed_idx on orders (derived_status, placed_at desc, id desc);
