-- 0066: the admin customers list, with order counts and refusal flags, as one
-- server-side read (docs/dashboard-realtime.md: the screen never reads order
-- rows or the users table itself).
--
-- The flag rule already exists in the settings and the data: 0010 seeds
-- refusal_flag_count (2) and refusal_window_days (90), and 0016 keeps
-- users.is_flagged in step on every new refusal. This list does not invent a
-- second threshold. It reads the same two settings, and it counts the refusals
-- inside the window at read time, because the stored flag only moves when a
-- refusal is inserted: a customer whose old refusals have aged out of the
-- window would stay flagged on the stored column for ever. So each row carries
--   flagged        the live answer (refusals in the window >= the setting)
--   is_flagged     the stored column, so the two can be compared
--   is_blocked     the stored column; this list never writes it
-- and the page header carries flag_at and window_days so the screen can say
-- what "flagged" means without a second call.
--
-- Who is listed: a customer is any live account (deleted_at is null) that has
-- placed an order or has a refusal on record. An account that never ordered is
-- not a customer yet and would only be noise for a person looking for debtors.
--
-- Order counts: orders is every order; delivered and lost use the order's
-- derived status ('delivered'; 'cancelled' or 'refused'), the same buckets as
-- admin_overview (0063). Open orders are the rest.
--
-- Search is one box over name, email and phone, case-insensitive, with the
-- LIKE wildcards escaped so a typed % or _ finds itself and not everything.
-- Paging is limit and offset, limit capped at 100, because the list grows with
-- the customer base and the screen must stay small (rule: small payloads).
--
-- Admin only, same guard and error shape as 0053 and 0065: P0001 with
-- admin_orders:not_signed_in or admin_orders:not_admin.

create or replace function admin_customers(
  p_search text default null,
  p_flagged_only boolean default false,
  p_limit int default 50,
  p_offset int default 0
) returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_limit int := least(greatest(coalesce(p_limit, 50), 1), 100);
  v_offset int := greatest(coalesce(p_offset, 0), 0);
  v_flag_at int := coalesce(setting_num('refusal_flag_count'), 2)::int;
  v_window int := coalesce(setting_num('refusal_window_days'), 90)::int;
  v_since timestamptz := now() - make_interval(days => v_window);
  v_q text := nullif(btrim(left(coalesce(p_search, ''), 100)), '');
  v_like text;
  v_total bigint;
  v_rows jsonb;
begin
  perform admin_orders_guard();
  if v_q is not null then
    v_like := '%' || replace(replace(replace(v_q, '\', '\\'), '%', '\%'), '_', '\_') || '%';
  end if;

  with base as (
    select u.id, u.display_name, u.email, u.phone, u.is_flagged, u.is_blocked,
           u.created_at,
           (select count(*) from orders o where o.customer_id = u.id) as orders,
           (select count(*) from orders o
             where o.customer_id = u.id and o.derived_status = 'delivered') as delivered,
           (select count(*) from orders o
             where o.customer_id = u.id
               and o.derived_status in ('cancelled', 'refused')) as lost,
           (select max(o.placed_at) from orders o where o.customer_id = u.id) as last_order_at,
           (select count(*) from refusals r
             where r.customer_id = u.id and r.at >= v_since) as refusals_window,
           (select count(*) from refusals r where r.customer_id = u.id) as refusals_total,
           (select max(r.at) from refusals r where r.customer_id = u.id) as last_refusal_at
      from users u
     where u.deleted_at is null
       and (v_like is null
            or u.display_name ilike v_like escape '\'
            or u.email ilike v_like escape '\'
            or u.phone ilike v_like escape '\')
  ),
  shown as (
    select b.*, (b.refusals_window >= v_flag_at) as flagged
      from base b
     where (b.orders > 0 or b.refusals_total > 0)
       and (not coalesce(p_flagged_only, false) or b.refusals_window >= v_flag_at)
  )
  select (select count(*) from shown),
         coalesce(jsonb_agg(jsonb_build_object(
           'id', s.id,
           'name', s.display_name,
           'email', s.email,
           'phone', s.phone,
           'orders', s.orders,
           'delivered', s.delivered,
           'lost', s.lost,
           'open', s.orders - s.delivered - s.lost,
           'last_order_at', s.last_order_at,
           'refusals', s.refusals_window,
           'refusals_total', s.refusals_total,
           'last_refusal_at', s.last_refusal_at,
           'flagged', s.flagged,
           'is_flagged', s.is_flagged,
           'is_blocked', s.is_blocked) order by s.flagged desc, s.refusals_window desc,
                 s.last_order_at desc nulls last, s.id), '[]'::jsonb)
    into v_total, v_rows
    from (select * from shown order by flagged desc, refusals_window desc,
                 last_order_at desc nulls last, id
           limit v_limit offset v_offset) s;

  return jsonb_build_object(
    'flag_at', v_flag_at,
    'window_days', v_window,
    'total', v_total,
    'limit', v_limit,
    'offset', v_offset,
    'rows', v_rows);
end $$;

revoke execute on function admin_customers(text, boolean, int, int) from public, anon;
grant execute on function admin_customers(text, boolean, int, int) to authenticated;
