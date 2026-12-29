-- 0374: changing the rider on a two-bag order stops at pickup, for the whole
-- order, or it does not happen at all.
--
-- rules-v1 Q52 (delegated by Ali, 51996583): "one rider per part. Admin can
-- reassign from the live board, and the reassignment stops at pickup: once a
-- bag is picked up or on the way the cash it collects follows the rider holding
-- it, so the admin's call is refused rather than moving it."
--
-- The defect: admin_assign_rider (0137) applied that rule one bag at a time. It
-- skipped a bag at picked_up or on_the_way and moved every other bag, so on a
-- two-bag order with one bag in a rider's hands the call half-applied - the bag
-- on the counter went to the new rider and the bag the old rider was carrying
-- stayed his. One order, two riders, and a console that said the rider had been
-- changed. The card offered it because the order's status is the earliest open
-- step (0026:36-40), so a bag at ready beside a bag at picked_up reads 'ready'.
--
-- Why the whole call and not the moved bags: the fee is written once per order,
-- at the first bag delivered (0060, 0105), so the bag left behind and the bag
-- moved are one trip and one fee. Half a change hands a rider a delivery with no
-- fee in it, which is a money outcome nobody chose - and this file changes no
-- fee, no split and no ledger row. The order simply does not move while any bag
-- of it is in a hand, and the admin reads why.
--
-- What the guard is not: it does not fire on a finished bag. A bag that is
-- delivered, cancelled or refused is terminal, its money is written, and the
-- remaining open bag of that order still needs a rider - refusing there would
-- strand it, because the pool excludes an order with a rider on any bag (0109).
--
-- Two readers change, and nothing else does:
--
--   admin_assign_rider   the guard moves from the loop to the order, and the
--                        loop's per-bag status filter goes with it (it cannot
--                        meet a picked-up bag any more). Same code, same offer
--                        rows, same audit row, same lock order: the orders row
--                        first, then the parts.
--   admin_order_json     one field, anyBagPickedUp, so the card can stop
--                        offering what the server refuses. statusCode cannot
--                        say it: it is the earliest open bag, not the latest.

create or replace function admin_assign_rider(p_order_id uuid, p_rider_id uuid) returns jsonb
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := admin_orders_guard();
  v_part record;
  v_count int := 0;
begin
  perform 1 from orders where id = p_order_id for update;
  if not found then
    raise exception using errcode = 'P0001', message = 'admin_orders:order_not_found';
  end if;
  -- Q52: the reassignment stops at pickup. One bag in a rider's hands is the
  -- whole order's answer: the call is refused, not half applied, so nobody is
  -- left pointing at a bag that moved away from him or given one that did not.
  if exists (
    select 1 from order_parts p
      join status_steps ss on ss.flow_code = p.flow_code and ss.code = p.status_code
     where p.order_id = p_order_id
       and p.fulfilment = 'delivery'
       and p.delivery_mode = 'platform_riders'
       and not ss.is_terminal
       and p.status_code in ('picked_up', 'on_the_way')
  ) then
    raise exception using errcode = 'P0001', message = 'admin_orders:already_picked_up';
  end if;
  if not exists (
    select 1 from riders r
     where r.user_id = p_rider_id and r.vendor_id is null and r.is_online
       and exists (select 1 from user_roles ur
                    where ur.user_id = r.user_id and ur.role = 'rider' and ur.status = 'approved')) then
    raise exception using errcode = 'P0001', message = 'admin_orders:rider_unavailable';
  end if;
  for v_part in
    select p.id from order_parts p
      join status_steps ss on ss.flow_code = p.flow_code and ss.code = p.status_code
     where p.order_id = p_order_id and p.fulfilment = 'delivery'
       and p.delivery_mode = 'platform_riders' and not ss.is_terminal
     order by p.created_at, p.id
  loop
    update order_parts set rider_id = p_rider_id where id = v_part.id;
    -- one accepted offer per part: moving the order to another rider updates
    -- it in place instead of stacking a second one (the audit_log keeps who
    -- held it before)
    update dispatch_offers
       set rider_id = p_rider_id, offered_at = now(), answered_at = now()
     where part_id = v_part.id and answer = 'accepted';
    if not found then
      insert into dispatch_offers (part_id, rider_id, answer, answered_at)
      values (v_part.id, p_rider_id, 'accepted', now());
    end if;
    v_count := v_count + 1;
  end loop;
  if v_count = 0 then
    -- nothing open to move: own-rider bags, pickup bags, or an order that is
    -- already finished. A picked-up bag cannot reach this line (the guard above)
    raise exception using errcode = 'P0001', message = 'admin_orders:not_assignable';
  end if;
  -- the parts changed, not the order row: touch it so Realtime tells every board
  update orders set updated_at = now() where id = p_order_id;
  insert into audit_log (actor_id, action, table_name, row_id, diff)
  values (v_uid, 'admin_assign_rider', 'orders', p_order_id::text,
          jsonb_build_object('rider_id', p_rider_id, 'parts', v_count));
  return admin_order_json(p_order_id);
end;
$$;

-- The card's own reading. admin_order_json (0233) is replaced with one field
-- added and nothing else changed.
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
                   where p.order_id = o.id and item_shown(i.cancelled_at, o.cancelled_at is not null or o.derived_status = 'cancelled' or p.status_code in ('cancelled', 'rejected', 'refused'))),
    'itemPreview', (select coalesce(jsonb_agg(jsonb_build_object(
                        'nameAr', coalesce(l.item_name ->> 'ar', l.item_name ->> 'en', ''),
                        'nameEn', coalesce(l.item_name ->> 'en', l.item_name ->> 'ar', ''),
                        'quantity', l.quantity,
                        'note', nullif(btrim(l.note), '')) order by l.created_at, l.id), '[]'::jsonb)
                      from (select i.id, i.created_at, i.item_name, i.quantity, i.note
                              from order_items i join order_parts p on p.id = i.part_id
                             where p.order_id = o.id and item_shown(i.cancelled_at, o.cancelled_at is not null or o.derived_status = 'cancelled' or p.status_code in ('cancelled', 'rejected', 'refused'))
                             order by i.created_at, i.id limit 3) l),
    -- the customer's request for the whole order (0232)
    'note', nullif(btrim(o.note), ''),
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
                                      p.rider_id, p.is_held, p.needs_preparation)),
    -- some open bag is already in a rider's hands, so the order cannot change
    -- rider (0374). statusCode cannot say it: it is the earliest open bag.
    'anyBagPickedUp', exists (
        select 1 from order_parts p
          join status_steps ss on ss.flow_code = p.flow_code and ss.code = p.status_code
         where p.order_id = o.id
           and p.fulfilment = 'delivery'
           and p.delivery_mode = 'platform_riders'
           and not ss.is_terminal
           and p.status_code in ('picked_up', 'on_the_way')),
    'needsConfirmationCall', o.needs_confirmation_call,
    'cancelReason', coalesce(o.cancel_reason, ''))
  from orders o left join users c on c.id = o.customer_id
  where o.id = p_order_id
$$;
