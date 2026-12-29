-- 0375: the pool card says when a scheduled order is for.
--
-- 0356 put orders.scheduled_for on the vendor's card and the rider's job card,
-- so the mom knows which order to cook at 18:00 and the rider who has taken a
-- bag knows it is for 19:00. The card a rider decides on was left out: a
-- scheduled part reaches the pool at its release, an hour before the slot
-- (0355), and the card said nothing about the slot, so a 19:00 order and an
-- order for now looked the same at the moment the rider chose between them.
-- A home kitchen is the case that makes it matter (0342): she cooks to a time,
-- and the rider who takes her food early has to know he is not riding out yet.
--
-- This is the last definition of the function, 0131's, with the one field
-- added. Nothing else changes, and the app reads it as null on a server that
-- has not had this migration: an older payload has no 'scheduled_for' key, and
-- the card then draws exactly what it drew before.

create or replace function rider_pool_card_json(p_order_id uuid) returns jsonb
language sql stable security definer set search_path = public, pg_temp as $$
  with w as (
    select p.id, p.ready_at, p.items_total, p.vendor_discount, p.promo_discount,
           p.needs_preparation,
           v.name as vendor_name, b.name as branch_name, b.address as branch_address,
           case when b.location is null or rl.location is null then null
                else st_distance(rl.location, b.location) end as distance_m
      from order_parts p
      join vendors v on v.id = p.vendor_id
      left join vendor_branches b on b.id = p.branch_id
      left join rider_locations rl on rl.rider_id = (select auth.uid())
     where p.order_id = p_order_id
       and part_waiting_for_rider(p.fulfilment, p.delivery_mode, p.status_code,
                                  p.rider_id, p.is_held, p.needs_preparation)
  )
  select jsonb_build_object(
    'order_id', o.id,
    'number', order_code(o.id),
    'ready_at', (select max(w.ready_at) from w),
    -- the slot the customer chose (0352), null for an order for now
    'scheduled_for', o.scheduled_for,
    -- whether anything still waiting in this order has to be cooked. False is
    -- the only honest answer for a cart whose waiting bags all have nothing to
    -- prepare, and it is what lets the card stop saying "ready time unknown"
    -- about a bag that has no ready time by design. Absent from an older
    -- server, the app keeps the old wording.
    'needs_preparation', coalesce((select bool_or(coalesce(w.needs_preparation, true))
                                     from w), true),
    'part_count', (select count(*) from w),
    'item_count', coalesce((select sum(i.quantity) from order_items i
                             join w on w.id = i.part_id
                            where i.cancelled_at is null), 0),
    -- The cash the rider takes at the door: every waiting bag, plus the order's
    -- one delivery fee unless a part was already delivered and the ledger has
    -- written it (0024). One order goes to one rider, so no other part can carry
    -- it first. This is the same guard rider_card_json (0101) uses, so the pool
    -- figure and the figure after the claim agree.
    'cash_piasters', coalesce((select sum(w.items_total - coalesce(w.vendor_discount, 0)
                                           - coalesce(w.promo_discount, 0)) from w), 0)
      + case when order_fee_ledgered(o.id) then 0
             else o.delivery_fee_total - coalesce(o.delivery_discount, 0) end,
    'delivery_fee_piasters', o.delivery_fee_total - coalesce(o.delivery_discount, 0),
    'delivery_fee_collected', order_fee_ledgered(o.id),
    'distance_m', (select round(min(w.distance_m))::bigint from w
                    where w.distance_m is not null),
    'vendors', coalesce((
      select jsonb_agg(jsonb_build_object(
               'vendor_name_ar', w.vendor_name ->> 'ar',
               'vendor_name_en', coalesce(w.vendor_name ->> 'en', w.vendor_name ->> 'ar'),
               'branch_name', w.branch_name,
               'branch_address', w.branch_address,
               'distance_m', case when w.distance_m is null then null
                                  else round(w.distance_m)::bigint end) order by w.id)
        from w), '[]'::jsonb),
    'server_time', now())
  from orders o
 where o.id = p_order_id
$$;
