-- 0250: one shift's figures, read for that shift and not for every shift.
--
-- 0248 wrote shift_money(p_shift) as
--
--   from shifts s
--   cross join lateral rider_money_window(s.rider_id, s.started_at, s.ended_at) w
--   where s.id = p_shift
--
-- A lateral is evaluated for every row of shifts before the id filter above it
-- is applied, so one call did one ledger scan per shift in the table. Nothing
-- noticed while only the rider's own card and the settle door called it: each
-- asks once, for one shift. admin_settlement_accounts asks once per rider, so
-- the settlements list paid 80 riders x 24 shifts = 1920 ledger scans to show
-- 24 shifts' worth of figures. perf-budgets measured the list at 151.9 ms
-- against its 55 ms budget; the same read was 13.5 ms before 0248, and the
-- EXPLAIN put 180.7 of the 181 ms inside the function scan.
--
-- The shift row is now read first and the window is asked about that one
-- shift, so an id that names no shift - including the null a rider with no
-- closed shift hands it - reads nothing at all. The arithmetic is unchanged:
-- same filters, same signs, same keys, still the one place a period's figures
-- are written, read by rider_shift_summary, admin_settlement_accounts and
-- admin_settle_shift.
create or replace function shift_money(p_shift uuid)
returns table (orders bigint, collected bigint, earned bigint, net bigint)
language sql stable security definer set search_path = public, pg_temp as $$
  with one as materialized (
    select s.id, s.rider_id, s.started_at, s.ended_at
      from shifts s
     where s.id = p_shift)
  select coalesce((select count(distinct e.order_id)
                     from ledger_entries e
                    where e.account_type = 'rider' and e.account_id = one.rider_id
                      and e.entry_type in ('cash_collected', 'rider_earning')
                      and e.order_id is not null
                      and e.created_at >= one.started_at
                      and (one.ended_at is null or e.created_at < one.ended_at)), 0)::bigint,
         w.collected, w.earned, w.net
    from one
    cross join lateral rider_money_window(one.rider_id, one.started_at, one.ended_at) w
$$;

comment on function shift_money(uuid) is
  'One shift''s deliveries and money (0188''s figures, 0187''s sums): the one '
  'place a period''s arithmetic is written, read by rider_shift_summary, '
  'admin_settlement_accounts and admin_settle_shift. No row for no shift, and '
  'no work at all for an id that names one (0250).';
