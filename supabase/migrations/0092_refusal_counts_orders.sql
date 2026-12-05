-- 0092: the refusal counts are order counts, not refusal-row counts.
--
-- 0066 counted rows in the refusals table. That table is keyed on part_id
-- (0006_orders.sql), so one refusal at the door of a three-part order writes
-- three rows and counted three times. The flag says "2 refused orders or
-- more", and place_order holds a flagged customer's order for a confirmation
-- call (0035_place_order.sql, Q27), so a customer who refused a single order
-- was being held for a call on every order after it.
--
-- The copy is right and the code moves to meet it: blocking or holding a
-- customer is the most consequential thing this flag does, and a count larger
-- than its own words say is a false positive that costs a customer. Counting
-- distinct orders is not a policy change; changing the words to match the old
-- count would be, and policy belongs to Ali.
--
-- Do not "optimise" this back to count(*): the unit is the point. 0066's own
-- read and the trigger that keeps users.refusal_count and users.is_flagged in
-- step both move here, so the live answer and the stored column agree.
--
-- No data is rewritten here. users.is_flagged and users.refusal_count only move
-- when a refusal is inserted (0016), so a customer already flagged under the
-- old unit keeps that flag until their next refusal. The admin list computes
-- the live answer itself (flagged) and shows the stored column beside it
-- (is_flagged), so the screen is right immediately; the stored column catches
-- up on the next refusal.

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
           -- orders, not refusal rows: one refusal at the door of a three-part
           -- order writes three rows, and counting rows flags a customer who
           -- refused once. The badge says "refused orders", so count orders.
           (select count(distinct p.order_id) from refusals r
              join order_parts p on p.id = r.part_id
             where r.customer_id = u.id and r.at >= v_since) as refusals_window,
           (select count(distinct p.order_id) from refusals r
              join order_parts p on p.id = r.part_id
             where r.customer_id = u.id) as refusals_total,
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

-- the same unit for the stored column, so the two cannot drift
create or replace function update_refusal_flag() returns trigger
language plpgsql as $$
declare
  v_window int := coalesce(setting_num('refusal_window_days'), 90);
  v_flag_at int := coalesce(setting_num('refusal_flag_count'), 2);
  v_count int;
begin
  -- distinct orders, not refusal rows: see the header of 0092
  select count(distinct p.order_id) into v_count
    from refusals r join order_parts p on p.id = r.part_id
   where r.customer_id = new.customer_id
     and r.at >= now() - make_interval(days => v_window);
  update users
     set refusal_count = v_count,
         is_flagged = v_count >= v_flag_at
   where id = new.customer_id;
  return new;
end;
$$;

-- the trigger itself is unchanged; 0016 created it and this only re-creates
-- the function it calls. Dropping and recreating keeps the migration re-runnable
-- and avoids a duplicate-trigger error on apply.
drop trigger if exists refusals_flag on refusals;

create trigger refusals_flag
  after insert on refusals
  for each row execute function update_refusal_flag();

-- One-time: release the people the old unit already flagged.
--
-- The trigger only recomputes on a new refusal, so a customer flagged on three
-- parts of one order would keep is_flagged = true for ever — and place_order
-- reads is_flagged, so the list being right would not have unblocked anyone.
-- Recomputing here is the whole point of the change: the people this migration
-- is meant to release are exactly the ones the old unit already wrote.
--
-- is_flagged has one writer, update_refusal_flag above; nothing else sets it, so
-- this cannot clear a flag a person set by hand.
update users u
   set refusal_count = c.n,
       is_flagged = c.n >= c.flag_at
  from (
    select u2.id,
           coalesce(setting_num('refusal_flag_count'), 2)::int as flag_at,
           (select count(distinct p.order_id)
              from refusals r join order_parts p on p.id = r.part_id
             where r.customer_id = u2.id
               and r.at >= now() - make_interval(days => coalesce(setting_num('refusal_window_days'), 90)::int)) as n
      from users u2
  ) c
 where c.id = u.id
   and (u.refusal_count is distinct from c.n
        or u.is_flagged is distinct from (c.n >= c.flag_at));
