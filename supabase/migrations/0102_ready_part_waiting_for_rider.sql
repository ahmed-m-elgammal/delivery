-- 0102: one definition of "waiting for a rider", and the order carries it.
--
-- 0102 and not 0101: 0101 is in flight on another branch (rider card cash to
-- collect), and the numbers stay unique across open PRs.
--
-- A ready delivery part on Marketak's own riders with nobody assigned is the
-- one thing dispatch exists for. Until now two surfaces each decided it in
-- their own words: the orders card tested the ORDER's derived status (a
-- two-part order with one ready part and one still cooking derives to
-- preparing, so the ready part read as moving), and dispatch tested the part
-- inside admin_stuck_orders and its own open list. Same answer today, three
-- places, and one of them cannot see a part inside an order that is not itself
-- ready.
--
-- The definition, once:
--
--   a part is waiting for a rider when it is a delivery part on platform
--   riders, its status is ready, no rider is assigned, and it is not held
--
-- part_waiting_for_rider holds it. admin_order_json exposes the order-level
-- answer as 'waitingForRider' = some part of this order is waiting, which is
-- what the orders card reads, so a part inside a part-cooking order still says
-- so on the card. Held orders stay out, as they do on dispatch.
--
-- admin_stuck_orders asks the same function, and keeps its own branch for a
-- ready part with nobody assigned ahead of it: that branch was 15 minutes
-- before this migration and it stays 15 minutes after it, for a part the vendor
-- carries as much as for one of ours. The shared definition is narrower (it is
-- about our riders), so on its own it would have pushed an own-riders part onto
-- the 20-minute assigned limit and flagged the most urgent case five minutes
-- late. Nothing about dispatch's timing changes here.
--
-- The clock does not change here: the wait starts at the ready event, which
-- 0087 and 0095 already put in place, and a part that never went ready has no
-- wait to report.

create or replace function part_waiting_for_rider(
  p_fulfilment text,
  p_delivery_mode text,
  p_status_code text,
  p_rider_id uuid,
  p_is_held boolean
) returns boolean
language sql immutable as $$
  select p_fulfilment = 'delivery'
     and p_delivery_mode = 'platform_riders'
     and p_status_code = 'ready'
     and p_rider_id is null
     and not coalesce(p_is_held, false)
$$;

comment on function part_waiting_for_rider(text, text, text, uuid, boolean) is
  'A ready delivery part on platform riders with nobody assigned: the one thing dispatch exists for. One definition, read by the orders card and by dispatch.';

revoke execute on function part_waiting_for_rider(text, text, text, uuid, boolean) from public, anon;


create or replace function admin_order_json(p_order_id uuid) returns jsonb
language sql stable security definer set search_path = public, pg_temp as $$
  select jsonb_build_object(
    'id', o.id,
    'code', order_code(o.id),
    'placedAt', o.placed_at,
    'statusCode', coalesce(o.derived_status, 'placed'),
    'vendorNamesAr', (select coalesce(jsonb_agg(coalesce(v.name ->> 'ar', v.name ->> 'en', '')
                                                order by p.created_at, p.id), '[]'::jsonb)
                        from order_parts p join vendors v on v.id = p.vendor_id
                       where p.order_id = o.id),
    'vendorNamesEn', (select coalesce(jsonb_agg(coalesce(v.name ->> 'en', v.name ->> 'ar', '')
                                                order by p.created_at, p.id), '[]'::jsonb)
                        from order_parts p join vendors v on v.id = p.vendor_id
                       where p.order_id = o.id),
    'fulfilment', case when exists (select 1 from order_parts p
                                     where p.order_id = o.id and p.fulfilment = 'delivery')
                       then 'delivery' else 'pickup' end,
    'deliveryMode', case when exists (select 1 from order_parts p
                                       where p.order_id = o.id and p.fulfilment = 'delivery'
                                         and p.delivery_mode = 'platform_riders')
                         or not exists (select 1 from order_parts p
                                         where p.order_id = o.id and p.fulfilment = 'delivery')
                         then 'platform_riders' else 'own_riders' end,
    'totalPiasters', o.total_payable,
    'discountPiasters', o.discount_total,
    'promoCode', (select p.code from promos p where p.id = o.promo_id),
    'paymentMethod', o.payment_method,
    'itemCount', (select coalesce(sum(i.quantity), 0)
                    from order_items i join order_parts p on p.id = i.part_id
                   where p.order_id = o.id and item_shown(i.cancelled_at, o.cancelled_at is not null or o.derived_status = 'cancelled' or p.status_code in ('cancelled', 'rejected'))),
    'itemPreview', (select coalesce(jsonb_agg(jsonb_build_object(
                        'nameAr', coalesce(l.item_name ->> 'ar', l.item_name ->> 'en', ''),
                        'nameEn', coalesce(l.item_name ->> 'en', l.item_name ->> 'ar', ''),
                        'quantity', l.quantity) order by l.created_at, l.id), '[]'::jsonb)
                      from (select i.id, i.created_at, i.item_name, i.quantity
                              from order_items i join order_parts p on p.id = i.part_id
                             where p.order_id = o.id and item_shown(i.cancelled_at, o.cancelled_at is not null or o.derived_status = 'cancelled' or p.status_code in ('cancelled', 'rejected'))
                             order by i.created_at, i.id limit 3) l),
    'customer', jsonb_build_object(
        'name', coalesce(c.display_name, ''),
        'phone', coalesce(nullif(o.address_phone, ''), c.phone, '')),
    'addressLine', coalesce(o.address_line, ''),
    'location', case when o.address_location is null then null
                     else jsonb_build_object(
                       'lat', st_y(o.address_location::geometry),
                       'lon', st_x(o.address_location::geometry)) end,
    'rider', (select jsonb_build_object('name', coalesce(r.display_name, ''),
                                        'phone', coalesce(r.phone, ''))
                from order_parts p join users r on r.id = p.rider_id
               where p.order_id = o.id
               order by p.created_at, p.id limit 1),
    'waitingForRider', exists (
        select 1 from order_parts p
         where p.order_id = o.id
           and part_waiting_for_rider(p.fulfilment, p.delivery_mode, p.status_code,
                                      p.rider_id, p.is_held)),
    'needsConfirmationCall', o.needs_confirmation_call,
    'cancelReason', coalesce(o.cancel_reason, ''))
  from orders o left join users c on c.id = o.customer_id
  where o.id = p_order_id
$$;

-- and dispatch asks the same question rather than keeping its own copy of it

create or replace function admin_stuck_orders()
returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_placed numeric := coalesce(setting_num('stuck_placed_min'), setting_num('vendor_alert_min'), 2);
  v_ready numeric := coalesce(setting_num('stuck_ready_min'), 15);
  v_assigned numeric := coalesce(setting_num('stuck_assigned_min'), 20);
  v_grace numeric := coalesce(setting_num('late_prep_grace_min'), 5);
begin
  perform admin_orders_guard();
  return (
    with cur as (
      select p.id, p.order_id, p.vendor_id, p.rider_id, p.status_code, p.fulfilment,
             p.delivery_mode, p.is_held, p.created_at, p.prep_time_min,
             coalesce((select max(e.at) from order_events e where e.part_id = p.id
                        and e.status_code = p.status_code), p.created_at) as since
        from order_parts p
        join status_steps s on s.flow_code = p.flow_code and s.code = p.status_code
       where not s.is_terminal and not p.is_held
    ), rule as (
      select c.*,
             case when c.status_code in ('placed', 'accepted', 'preparing') then 'vendor'
                  when c.status_code in ('ready', 'picked_up', 'on_the_way') then 'rider'
                  when c.status_code = 'ready_for_pickup' then 'customer' end as waiting_on,
             case when c.status_code = 'placed' then v_placed
                  when c.status_code in ('accepted', 'preparing')
                    then coalesce(c.prep_time_min, v_ready) + v_grace
                  -- a ready part with nobody assigned keeps its 15 minutes whatever
                  -- carries it: an own-riders part is no less urgent than ours
                  when c.status_code = 'ready' and c.rider_id is null then v_ready
                  when part_waiting_for_rider(c.fulfilment, c.delivery_mode, c.status_code,
                                              c.rider_id, c.is_held) then v_ready
                  when c.status_code = 'ready' then v_assigned
                  when c.status_code = 'ready_for_pickup' then v_ready end as limit_min
        from cur c
    ), late as (
      select r.*, extract(epoch from now() - r.since) / 60 - r.limit_min as over
        from rule r where r.limit_min is not null
    )
    select jsonb_build_object('as_of', now(), 'rows', coalesce((select jsonb_agg(jsonb_build_object(
      'order_code', order_code(l.order_id), 'part_id', l.id, 'status', l.status_code,
      'age_min', round((extract(epoch from now() - l.created_at) / 60)::numeric, 1),
      'stuck_over_min', round(l.over::numeric, 1), 'waiting_on', l.waiting_on,
      'vendor', v.name, 'rider', u.display_name,
      'alert_fired_at', (select max(a.fired_at) from alerts a
                          where a.part_id = l.id and a.kind = 'vendor_not_accepted'))
      order by l.over desc, l.id)
        from (select * from late where over > 0 order by over desc, id limit 300) l
        join vendors v on v.id = l.vendor_id left join users u on u.id = l.rider_id), '[]'::jsonb))
  );
end $$;

