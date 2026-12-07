-- 0138: three numbers that said "parts" now say "orders", because the label and
-- the list behind each one are orders. One decision applied three times, not
-- three unrelated changes:
--
--   admin_cash_position().riders[].open_parts    the riders list's "Orders open"
--   admin_list_riders().[].activeOrders          the riders list's own column
--   admin_vendors_list().[].orders_today         the vendors list's "Orders today"
--
-- The JSON names do not change: `open_parts` and `activeOrders` keep their keys
-- and now hold a count of orders. Renaming a key breaks the screens that read
-- it, and the label was already "orders".
--
-- A rider carrying both bags of one order counted twice, and so did a vendor
-- whose order had two bags from it. Each is now count(distinct <order>), and
-- orders_today reads the order's own Cairo placed day rather than the part's
-- created_at, so an order placed just before midnight does not fall into the
-- next day because its second bag was created a moment later.
--
-- Bodies copied verbatim from 0068, 0112 and 0055 apart from those counts.

create or replace function admin_cash_position() returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_risk_h int := coalesce(setting_num('cash_risk_age_hours'), 24)::int;
  v_riders jsonb;
  v_vendors jsonb;
  v_customers jsonb;
  v_rider_cash bigint;
  v_rider_risk bigint;
  v_vendor_owed bigint;
  v_debt bigint;
begin
  perform admin_orders_guard();

  with f as (select * from kpi_fifo('rider')),
  open_parts as (
    select p.rider_id, count(distinct p.order_id) as n from order_parts p
     where p.rider_id is not null
       and not exists (select 1 from status_steps ss
                        where ss.flow_code = p.flow_code and ss.code = p.status_code and ss.is_terminal)
     group by p.rider_id
  ), rows as (
    select r.user_id, u.display_name, u.phone, coalesce(f.balance, 0) as balance, f.oldest_at,
           coalesce(o.n, 0) as open_parts
      from riders r join users u on u.id = r.user_id
      left join f on f.account_id = r.user_id
      left join open_parts o on o.rider_id = r.user_id
     where r.vendor_id is null and (coalesce(f.balance, 0) <> 0 or coalesce(o.n, 0) > 0)
  )
  select coalesce(jsonb_agg(jsonb_build_object(
           'rider_id', user_id, 'name', display_name, 'phone', phone, 'balance', balance,
           'oldest_at', oldest_at,
           'age_hours', round(extract(epoch from now() - oldest_at) / 3600.0, 1),
           'open_parts', open_parts) order by balance desc, display_name), '[]'::jsonb),
         coalesce(sum(balance) filter (where balance > 0), 0)::bigint,
         coalesce(sum(balance) filter (where balance > 0
                    and oldest_at < now() - make_interval(hours => v_risk_h)), 0)::bigint
    into v_riders, v_rider_cash, v_rider_risk
    from (select * from rows order by balance desc, display_name limit 300) x;

  with f as (select * from kpi_fifo('vendor'))
  select coalesce(jsonb_agg(jsonb_build_object(
           'vendor_id', v.id, 'name', v.name, 'balance', f.balance, 'oldest_at', f.oldest_at,
           'age_hours', round(extract(epoch from now() - f.oldest_at) / 3600.0, 1))
           order by f.balance desc, v.slug), '[]'::jsonb),
         coalesce(sum(f.balance) filter (where f.balance > 0), 0)::bigint
    into v_vendors, v_vendor_owed
    from f join vendors v on v.id = f.account_id where f.balance <> 0;

  select jsonb_build_object('debt', coalesce(sum(balance), 0)::bigint, 'count', count(*),
                            'oldest_at', min(oldest_at)),
         coalesce(sum(balance), 0)::bigint
    into v_customers, v_debt
    from kpi_fifo('customer') where balance > 0;

  return jsonb_build_object(
    'as_of', now(),
    'riders', v_riders,
    'vendors', v_vendors,
    'customers', v_customers,
    'totals', jsonb_build_object(
      'rider_cash', v_rider_cash, 'vendor_owed', v_vendor_owed, 'customer_debt', v_debt),
    'at_risk', jsonb_build_object(
      'age_hours', v_risk_h, 'rider_cash', v_rider_risk, 'customer_debt', v_debt,
      'total', v_rider_risk + v_debt, 'vendor_owed_memo', v_vendor_owed));
end $$;

create or replace function admin_list_riders() returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
begin
  perform admin_orders_guard();
  return coalesce((
    with terminal as (
      select coalesce(array_agg(ss.code), '{}') as codes
        from status_steps ss where ss.is_terminal),
    open_parts as (
      select p.rider_id, count(distinct p.order_id) as cnt
        from order_parts p, terminal t
       where p.rider_id is not null
         and p.status_code <> all (t.codes)
       group by p.rider_id)
    select jsonb_agg(jsonb_build_object(
             'id', r.user_id,
             'name', coalesce(u.display_name, ''),
             'phone', coalesce(u.phone, ''),
             'online', r.is_online,
             'activeOrders', coalesce(op.cnt, 0))
           order by r.is_online desc, u.display_name, r.user_id)
      from riders r
      join users u on u.id = r.user_id
      left join open_parts op on op.rider_id = r.user_id
     where r.vendor_id is null
       and exists (select 1 from user_roles ur
                    where ur.user_id = r.user_id and ur.role = 'rider' and ur.status = 'approved')),
    '[]'::jsonb);
end;
$$;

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
      -- subquery run once per vendor row
      select op.vendor_id, count(distinct o.id) as n
        from orders o join order_parts op on op.order_id = o.id
       where o.placed_at >= (date_trunc('day', now() at time zone 'Africa/Cairo') at time zone 'Africa/Cairo')
       group by op.vendor_id)
    select jsonb_agg(jsonb_build_object(
      'id', v.id, 'slug', v.slug, 'type_code', v.type_code, 'name', v.name,
      'status', v.status, 'delivery_mode', v.delivery_mode,
      'supports_pickup', v.supports_pickup, 'is_busy', v.is_busy,
      'orders_today', coalesce(t.n, 0),
      'commission_pct_override', v.commission_pct_override,
      'branch_count', (select count(*) from vendor_branches b where b.vendor_id = v.id),
      'staff_count', (select count(*) from vendor_staff s where s.vendor_id = v.id),
      'pending_edits', (select count(*) from item_edits e where e.vendor_id = v.id and e.status = 'pending'),
      'created_at', v.created_at) order by v.created_at desc)
    from vendors v left join today_orders t on t.vendor_id = v.id), '[]'::jsonb);
end $$;
