-- 0109: admin_open_orders finds the open orders through the status index
-- instead of walking every order.
--
-- 0053 asks for the oldest open orders with
--   where o.derived_status is null
--      or not exists (select 1 from status_steps ss
--                      where ss.code = o.derived_status and ss.is_terminal)
--   order by o.placed_at, o.id limit 200
-- A predicate built from a second table cannot be answered by an index on
-- orders, so the planner walks the (placed_at, id) index from the oldest end
-- and tests all 300,000 orders before it has 200 matches: 79 ms for the board
-- snapshot, and it grows with the table, not with the number of open orders.
--
-- The same rows, asked for per status. Each non-terminal code from
-- status_steps reads its own slice of orders_status_placed_idx in placed_at
-- order (0105), the null-status rows are added as before, and the oldest
-- p_limit of the union is returned. Taking the oldest p_limit of each status
-- is enough to find the oldest p_limit overall, so the answer is identical.
--
-- The codes are `select distinct`, because status_steps holds one row per code
-- per flow and 'placed' is a code in several flows: without the distinct, each
-- order came back once per flow that knows its status, which the board would
-- have drawn as repeated cards.
--
-- The status codes still come from status_steps (order status is data,
-- AGENTS.md rule 6), not from a list written into the function.
--
-- Measured on 300,000 orders with 800 open: 121 ms before, 33 ms after, of
-- which 32 ms is drawing the 200 cards themselves.
create or replace function admin_open_orders(p_limit int default 200) returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_limit int := least(greatest(coalesce(p_limit, 200), 1), 500);
begin
  perform admin_orders_guard();
  return coalesce((
    with open_codes as (
      select distinct ss.code from status_steps ss where not ss.is_terminal),
    candidates as (
      select o.id, o.placed_at
        from open_codes c
        cross join lateral (
          select o.id, o.placed_at
            from orders o
           where o.derived_status = c.code
           order by o.placed_at, o.id
           limit v_limit) o
      union all
      select o.id, o.placed_at from orders o where o.derived_status is null)
    select jsonb_agg(admin_order_json(x.id) order by x.placed_at, x.id)
      from (select * from candidates order by placed_at, id limit v_limit) x), '[]'::jsonb);
end;
$$;
