-- 0131: the pool card knows a bag with nothing to prepare has no ready time.
--
-- 0121 put a no-prep part in the pool at placement, where ready_at is null by
-- design, so the card a rider decides on read "Ready time unknown": the same
-- fault-sounding line the order card was fixed to stop saying (0126), on the
-- screen where the rider is choosing whether to take the bag. The card cannot
-- tell "no ready time yet" from "nothing to prepare" from the clock alone, so
-- the payload says which it is.
--
-- needs_preparation is true when any waiting bag in the order still has to be
-- cooked, and false only when every waiting bag can be collected now. It speaks
-- for the bags claimable at this moment, not for the whole cart: a mixed cart
-- with the bottle waiting and the dish still cooking reads "collect it now",
-- which is true of what the card is offering, and the dish joins the rider
-- through 0130 when it goes ready. Nothing else in rider_pool_card_json changes.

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
