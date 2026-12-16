-- 0217: what each screen reads now that a refusal is its own terminal step.
--
-- A refused part leaves the live board, so three readers that ask "did this
-- container end in a cancel" would hide its food, and the board's sales sum
-- would count it as money the vendor earned. This is the same correction 0099
-- made for a cancelled part, applied to the new step:
--
--   admin_order_json      the admin's card shows the refused lines and its
--                         item count, so the order does not read as empty
--   vendor_card_json      the vendor's card does the same
--   vendor_order_history  the day's rows show the lines, and a refused part
--                         gets a closed_at
--   vendor_board          refused parts are not sales, and the board now
--                         carries them in their own list, with the reason CODE
--                         (never the admin's free text, which can carry
--                         customer details) and whether the vendor was paid.
--                         The amounts ride on the decision row, so no card runs
--                         a ledger query (0058:96-104 aggregates every card in
--                         one jsonb_agg).
--
-- Nothing here changes a rule: every substitution adds 'refused' beside
-- 'cancelled' and 'rejected' where the code already meant "this part ended in a
-- cancel".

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
                        'quantity', l.quantity) order by l.created_at, l.id), '[]'::jsonb)
                      from (select i.id, i.created_at, i.item_name, i.quantity
                              from order_items i join order_parts p on p.id = i.part_id
                             where p.order_id = o.id and item_shown(i.cancelled_at, o.cancelled_at is not null or o.derived_status = 'cancelled' or p.status_code in ('cancelled', 'rejected', 'refused'))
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
                                      p.rider_id, p.is_held, p.needs_preparation)),
    'needsConfirmationCall', o.needs_confirmation_call,
    'cancelReason', coalesce(o.cancel_reason, ''))
  from orders o left join users c on c.id = o.customer_id
  where o.id = p_order_id
$$;

create or replace function vendor_card_json(p_part_id uuid) returns jsonb
language sql stable security definer set search_path = public, pg_temp as $$
  select jsonb_build_object(
    'part_id', p.id,
    'number', order_code(p.order_id),
    'status', p.status_code,
    -- whether anything in this part needs the kitchen: a part the system
    -- accepted at placement says so, so the card does not offer markReady for
    -- an order with nothing to mark (0119, 0126)
    'needs_preparation', p.needs_preparation,
    'fulfilment', p.fulfilment,
    'delivery_mode', p.delivery_mode,
    'total_piasters', p.items_total,
    'placed_at', p.created_at,
    'accept_deadline_at', case when p.status_code = 'placed'
      then coalesce(p.release_at, p.created_at)
           + make_interval(mins => coalesce(setting_num('vendor_alert_min'), 2)::int)
      end,
    'accepted_at', p.accepted_at,
    'prep_minutes', p.prep_time_min,
    'area', o.address_line,
    'customer_name', u.display_name,
    'customer_phone', coalesce(o.address_phone, u.phone),
    'lines', coalesce((
      select jsonb_agg(jsonb_build_object(
               'name_ar', i.item_name ->> 'ar',
               'name_en', coalesce(i.item_name ->> 'en', i.item_name ->> 'ar'),
               'quantity', i.quantity) order by i.created_at, i.id)
        from order_items i
       where i.part_id = p.id and item_shown(i.cancelled_at, p.status_code in ('cancelled', 'rejected', 'refused'))), '[]'::jsonb),
    'item_count', coalesce((
      select sum(i.quantity) from order_items i
       where i.part_id = p.id and item_shown(i.cancelled_at, p.status_code in ('cancelled', 'rejected', 'refused'))), 0),
    'rider', case when p.rider_id is null then null else jsonb_build_object(
      'name', r.display_name,
      'phone', r.phone,
      'assigned_at', coalesce(
        (select max(d.answered_at) from dispatch_offers d
          where d.part_id = p.id and d.rider_id = p.rider_id
            and d.answer = 'accepted'), p.updated_at)) end)
  from order_parts p
  join orders o on o.id = p.order_id
  left join users u on u.id = o.customer_id
  left join users r on r.id = p.rider_id
  where p.id = p_part_id
$$;

create or replace function vendor_order_history(p_branch_id uuid, p_day date default null)
returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_vendor uuid;
  v_day date := coalesce(p_day, (now() at time zone 'Africa/Cairo')::date);
  v_from timestamptz;
  v_to timestamptz;
  v_rows jsonb;
  v_totals jsonb;
begin
  if (select auth.uid()) is null then
    raise exception 'vendor_order:not_signed_in' using errcode = 'P0001';
  end if;
  select vendor_id into v_vendor from vendor_branches where id = p_branch_id;
  if v_vendor is null or not is_vendor_member(v_vendor) then
    raise exception 'vendor_order:not_your_order' using errcode = 'P0001';
  end if;
  -- a Cairo calendar day: the branch closes after midnight
  v_from := v_day::timestamp at time zone 'Africa/Cairo';
  v_to := (v_day + 1)::timestamp at time zone 'Africa/Cairo';

  select coalesce(jsonb_agg(jsonb_build_object(
           'part_id', p.id,
           'number', order_code(p.order_id),
           'status', p.status_code,
           'fulfilment', p.fulfilment,
           'delivery_mode', p.delivery_mode,
           'total_piasters', p.items_total,
           'placed_at', p.created_at,
           'closed_at', (select max(e.at) from order_events e
                          where e.part_id = p.id
                            and e.status_code in ('delivered', 'collected',
                                                  'cancelled', 'rejected', 'refused')),
           'item_count', coalesce((select sum(i.quantity) from order_items i
                                    where i.part_id = p.id and item_shown(i.cancelled_at, p.status_code in ('cancelled', 'rejected', 'refused'))), 0),
           'customer_name', u.display_name,
           -- who ends up holding the cash: the branch for pickup and its own
           -- riders, a platform rider otherwise
           'cash_holder', case when p.fulfilment = 'pickup'
                                or p.delivery_mode = 'own_riders'
                               then 'vendor' else 'rider' end
         ) order by p.created_at desc), '[]'::jsonb)
    into v_rows
    from order_parts p
    join orders o on o.id = p.order_id
    left join users u on u.id = o.customer_id
   where p.branch_id = p_branch_id and not p.is_held
     and p.created_at >= v_from and p.created_at < v_to;

  select jsonb_build_object(
           'orders', count(*),
           'sold_piasters', coalesce(sum(p.items_total) filter (where st.kind = 'normal'), 0),
           'open_piasters', coalesce(sum(p.items_total)
             filter (where st.kind = 'normal' and not st.is_terminal), 0),
           'collected_piasters', coalesce(sum(p.items_total)
             filter (where st.kind = 'normal' and st.is_terminal), 0),
           'pickup_piasters', coalesce(sum(p.items_total) filter (where st.kind = 'normal'
             and st.is_terminal and p.fulfilment = 'pickup'), 0),
           'own_rider_piasters', coalesce(sum(p.items_total) filter (where st.kind = 'normal'
             and st.is_terminal and p.fulfilment = 'delivery'
             and p.delivery_mode = 'own_riders'), 0),
           'platform_piasters', coalesce(sum(p.items_total) filter (where st.kind = 'normal'
             and st.is_terminal and p.delivery_mode = 'platform_riders'), 0),
           'lost_piasters', coalesce(sum(p.items_total)
             filter (where st.kind in ('cancel', 'reject')), 0),
           'cancelled', count(*) filter (where st.kind = 'cancel'),
           'rejected', count(*) filter (where st.kind = 'reject'))
    into v_totals
    from order_parts p
    join status_steps st on st.flow_code = p.flow_code and st.code = p.status_code
   where p.branch_id = p_branch_id and not p.is_held
     and p.created_at >= v_from and p.created_at < v_to;

  return jsonb_build_object('day', v_day, 'from', v_from, 'to', v_to,
                            'orders', v_rows, 'totals', v_totals,
                            'server_time', now());
end;
$$;

create or replace function vendor_board(p_branch_id uuid) returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_vendor uuid;
  v_cards jsonb;
  v_refused jsonb;
  v_sales bigint;
  v_busy boolean;
  v_until timestamptz;
begin
  if (select auth.uid()) is null then
    raise exception 'vendor_order:not_signed_in' using errcode = 'P0001';
  end if;
  select vendor_id into v_vendor from vendor_branches where id = p_branch_id;
  if v_vendor is null or not is_vendor_member(v_vendor) then
    raise exception 'vendor_order:not_your_order' using errcode = 'P0001';
  end if;

  select coalesce(jsonb_agg(vendor_card_json(p.id) order by p.created_at desc), '[]'::jsonb)
    into v_cards
    from order_parts p
   where p.branch_id = p_branch_id and not p.is_held
     and p.status_code = any (vendor_board_statuses());

  -- sales count once the vendor has accepted, for the Cairo calendar day. A
  -- refused part is not a sale: nobody bought it and, unless the map says the
  -- vendor bears it, the vendor is paid for the food out of the refusal.
  select coalesce(sum(p.items_total), 0) into v_sales
    from order_parts p
   where p.branch_id = p_branch_id and not p.is_held
     and p.accepted_at >= date_trunc('day', now() at time zone 'Africa/Cairo')
                          at time zone 'Africa/Cairo'
     and p.status_code not in ('cancelled', 'rejected', 'refused');

  -- Today's refusals, newest first: the reason code and the payout line. The
  -- vendor reads this through the definer function, so no policy on refusals or
  -- part_outcomes has to widen for them.
  select coalesce(jsonb_agg(jsonb_build_object(
           'part_id', p.id,
           'number', order_code(p.order_id),
           'outcome_id', o.id,
           'reason', o.reason_code,
           'at', o.at,
           'food_piasters', o.food_piasters + o.returnable_piasters,
           'payer_food', o.payer_food,
           'vendor_paid', o.payer_food in ('customer', 'platform', 'rider'),
           'item_count', coalesce((select sum(i.quantity) from order_items i
                                    where i.part_id = p.id), 0),
           'customer_name', u.display_name) order by o.at desc), '[]'::jsonb)
    into v_refused
    from part_outcomes o
    join order_parts p on p.id = o.part_id
    join orders ord on ord.id = o.order_id
    left join users u on u.id = ord.customer_id
   where p.branch_id = p_branch_id
     -- a refusal decision, not a theft: theft is recorded on a part that already
     -- ended and moves money only, so it must not appear as today's refused food
     and o.outcome = 'refused'
     and o.at >= date_trunc('day', now() at time zone 'Africa/Cairo')
                  at time zone 'Africa/Cairo';

  select vendor_is_busy(v_vendor), v.busy_until into v_busy, v_until
    from vendors v where v.id = v_vendor;

  return jsonb_build_object('orders', v_cards, 'refused', v_refused,
                            'today_sales_piasters', v_sales,
                            'is_busy', coalesce(v_busy, false),
                            'busy_until', case when coalesce(v_busy, false) then v_until end,
                            'server_time', now());
end;
$$;

