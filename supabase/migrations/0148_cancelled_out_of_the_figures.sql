-- 0148: a cancelled order leaves the rider figures, and keeps its own line in
-- orders today.
--
-- Ali, 8 Dec 2026: "Cancelled orders: drop them from the rider figures
-- entirely, so a rider is never credited for an order that was cancelled.
-- Keep them in orders today, but on their own line rather than mixed into the
-- total, so the count is still visible."
--
-- Three pieces, and no fourth:
--
--   kpi_order_cancelled(order)          one definition of "this order was
--                                       cancelled", read by both figures below
--   admin_rider_economics(period)       deliveries, fee orders, earnings and
--                                       commission no longer count a cancelled
--                                       order. cash_held is untouched: it is a
--                                       balance of what the ledger says the
--                                       rider is holding, not a period figure,
--                                       and a cancel that reverses a collection
--                                       nets to zero there on its own.
--   admin_vendors_list().orders_today   the total is orders the vendor served
--                                       today; a cancelled one is counted in a
--                                       new key, orders_today_cancelled, so the
--                                       screen can show it on its own line.
--
-- "Cancelled" is read the way the rest of the schema reads it: an order that
-- was cancelled outright (cancelled_at, 0006) or one whose derived status
-- (0026) is cancelled, which is what a vendor's reject produces and what a
-- cancel of every bag produces.
--
-- Bodies are 0068's and 0138's verbatim apart from those three changes, so the
-- held-order rule, the FIFO balance and every other number are as they landed.
-- The JSON names that existed keep their names: orders_today still holds the
-- total, and only the new key is new.

create or replace function kpi_order_cancelled(p_order_id uuid) returns boolean
language sql stable set search_path = public, pg_temp as $$
  select exists (select 1 from orders where id = p_order_id
                 and (cancelled_at is not null or derived_status = 'cancelled'))
$$;
comment on function kpi_order_cancelled(uuid) is
  'An order nobody was served on: cancelled outright, or derived as cancelled (0026). One definition, read by the rider figures and the vendors list.';
revoke execute on function kpi_order_cancelled(uuid) from public, anon, authenticated;

create or replace function admin_rider_economics(p_period text default '7d') returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_from timestamptz; v_to timestamptz; v_rows jsonb;
begin
  perform admin_orders_guard();
  select r.from_at, r.to_at into v_from, v_to from admin_kpi_range(p_period) r;

  with earn as (
    select le.account_id as rider_id, le.order_id, -le.amount as earning,
           coalesce((select sum(pf.amount) from ledger_entries pf
                      where pf.order_id = le.order_id and pf.entry_type = 'platform_fee'
                        and pf.account_type = 'platform'), 0) as commission
      from ledger_entries le
     where le.account_type = 'rider' and le.entry_type = 'rider_earning'
       and le.created_at >= v_from and le.created_at <= v_to
       and not kpi_order_held(le.order_id)
       and not kpi_order_cancelled(le.order_id)
  ), per as (
    select rider_id, count(*) as fee_orders, sum(earning)::bigint as earnings,
           sum(commission)::bigint as commission
      from earn group by rider_id
  ), done as (
    select le.account_id as rider_id, count(distinct le.part_id) as deliveries
      from ledger_entries le
     where le.account_type = 'rider' and le.entry_type = 'cash_collected' and le.part_id is not null
       and le.created_at >= v_from and le.created_at <= v_to
       and not kpi_order_held(le.order_id)
       and not kpi_order_cancelled(le.order_id)
     group by le.account_id
  ), f as (select * from kpi_fifo('rider')),
  rows as (
    select r.user_id, u.display_name, coalesce(d.deliveries, 0) as deliveries,
           coalesce(p.fee_orders, 0) as fee_orders, coalesce(p.earnings, 0) as earnings,
           coalesce(p.commission, 0) as commission, coalesce(f.balance, 0) as cash_held
      from riders r join users u on u.id = r.user_id
      left join per p on p.rider_id = r.user_id
      left join done d on d.rider_id = r.user_id
      left join f on f.account_id = r.user_id
     where r.vendor_id is null and (p.rider_id is not null or d.rider_id is not null)
     order by coalesce(p.earnings, 0) + coalesce(p.commission, 0) desc, u.display_name
     limit 300
  )
  select coalesce(jsonb_agg(jsonb_build_object(
           'rider_id', user_id, 'name', display_name, 'deliveries', deliveries,
           'fee_orders', fee_orders, 'fees_collected', earnings + commission,
           'earnings', earnings, 'commission', commission,
           'avg_fee', case when fee_orders > 0 then round((earnings + commission)::numeric / fee_orders)::bigint else 0 end,
           'avg_earning', case when fee_orders > 0 then round(earnings::numeric / fee_orders)::bigint else 0 end,
           'cash_held', cash_held) order by earnings + commission desc, display_name), '[]'::jsonb)
    into v_rows from rows;

  return jsonb_build_object('period', p_period, 'riders', v_rows);
end $$;
revoke execute on function admin_rider_economics(text) from public, anon;
grant execute on function admin_rider_economics(text) to authenticated;

create or replace function admin_vendors_list()
returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
begin
  if not is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;
  return coalesce((
    with today_orders as (
      -- one pass over today's orders, grouped by vendor, instead of a count
      -- subquery run once per vendor row. Cancelled orders are counted, but on
      -- their own line: Ali's decision, 8 Dec 2026, is that the total is the
      -- orders the vendor actually served today and a cancelled one is shown
      -- beside it rather than mixed in.
      select op.vendor_id,
             count(distinct o.id) filter (where not kpi_order_cancelled(o.id)) as n,
             count(distinct o.id) filter (where kpi_order_cancelled(o.id)) as cancelled_n
        from orders o join order_parts op on op.order_id = o.id
       where o.placed_at >= (date_trunc('day', now() at time zone 'Africa/Cairo') at time zone 'Africa/Cairo')
       group by op.vendor_id)
    select jsonb_agg(jsonb_build_object(
      'id', v.id, 'slug', v.slug, 'type_code', v.type_code, 'name', v.name,
      'status', v.status, 'delivery_mode', v.delivery_mode,
      'supports_pickup', v.supports_pickup, 'is_busy', v.is_busy,
      'orders_today', coalesce(t.n, 0),
      'orders_today_cancelled', coalesce(t.cancelled_n, 0),
      'commission_pct_override', v.commission_pct_override,
      'branch_count', (select count(*) from vendor_branches b where b.vendor_id = v.id),
      'staff_count', (select count(*) from vendor_staff s where s.vendor_id = v.id),
      'pending_edits', (select count(*) from item_edits e where e.vendor_id = v.id and e.status = 'pending'),
      'created_at', v.created_at) order by v.created_at desc)
    from vendors v left join today_orders t on t.vendor_id = v.id), '[]'::jsonb);
end $$;
