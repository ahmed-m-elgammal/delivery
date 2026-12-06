-- PROOF ONLY, never merge. This migration redefines rider_pool_card_json with
-- the order_fee_ledgered guard removed, so the card adds the order's delivery
-- fee even when the ledger has already written it. It exists to show that
-- supabase/tests/0109_rider_claim_pool_edges.sql can go red: on the order whose
-- fee is already on the ledger the card then says 7125 instead of 4000, and the
-- assertion "the fee is already on the ledger, so the card promises the waiting
-- bag only and names no second fee" fails. Delete this branch after reading it.

create or replace function rider_pool_card_json(p_order_id uuid) returns jsonb
language sql stable security definer set search_path = public, pg_temp as $$
  with w as (
    select p.id, p.ready_at, p.items_total, p.vendor_discount, p.promo_discount,
           v.name as vendor_name, b.name as branch_name, b.address as branch_address,
           case when b.location is null or rl.location is null then null
                else st_distance(rl.location, b.location) end as distance_m
      from order_parts p
      join vendors v on v.id = p.vendor_id
      left join vendor_branches b on b.id = p.branch_id
      left join rider_locations rl on rl.rider_id = (select auth.uid())
     where p.order_id = p_order_id
       and part_waiting_for_rider(p.fulfilment, p.delivery_mode, p.status_code,
                                  p.rider_id, p.is_held)
  )
  select jsonb_build_object(
    'order_id', o.id,
    'number', order_code(o.id),
    'ready_at', (select max(w.ready_at) from w),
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
      + o.delivery_fee_total - coalesce(o.delivery_discount, 0),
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
