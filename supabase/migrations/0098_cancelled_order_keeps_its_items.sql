-- 0098: a cancelled order keeps what was ordered.
--
-- Cancelling an order sets cancelled_at on its lines (0036:98, 0053:277), and
-- every card that lists a line filters `cancelled_at is null`. That is right for
-- a line cancelled on its own while the order is still going: the customer took
-- an item off, and the card should show what is still coming.
--
-- It is wrong when the whole thing was cancelled. The card then reports zero
-- items and an empty preview, so the admin who opens the order to see why it was
-- cancelled is shown nothing to look at, and the vendor's day history counts a
-- cancelled part as an order with no food in it. The lines are not "not ordered";
-- they are "ordered, then cancelled with the order".
--
-- One rule, in one place:
--
--   an item shows when it was not cancelled, or when its container was
--
-- and the container is the order on the admin card, the part on the vendor side.
-- A line cancelled inside a live order is still hidden, which is the behaviour
-- that already worked.
--
-- Not every reader is changed on purpose: the ledger functions (0015, 0020,
-- 0024) and vendor_sales_insights (0072) filter cancelled lines to keep money
-- and sales right, and they must keep doing that. This is about what a card
-- shows, not about what is owed.
--
-- Why a new number and not an edit to 0058 or 0083: marketak-test records a
-- sha256 of every file it applies and refuses to re-apply a recorded one
-- (tools/apply_migrations_supabase.sh, drift guard), so an edited file is drift
-- and blocks every apply behind it.

create or replace function item_shown(p_item_cancelled_at timestamptz, p_container_cancelled boolean)
returns boolean
language sql immutable as $$
  -- the line itself was not cancelled, or the order or part it belongs to was
  select p_item_cancelled_at is null or coalesce(p_container_cancelled, false)
$$;

comment on function item_shown(timestamptz, boolean) is
  'Whether a card shows an order line: every live line, and every line of an order or part that was cancelled as a whole. A line cancelled inside a live order stays hidden.';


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
                   where p.order_id = o.id and item_shown(i.cancelled_at, o.cancelled_at is not null)),
    'itemPreview', (select coalesce(jsonb_agg(jsonb_build_object(
                        'nameAr', coalesce(l.item_name ->> 'ar', l.item_name ->> 'en', ''),
                        'nameEn', coalesce(l.item_name ->> 'en', l.item_name ->> 'ar', ''),
                        'quantity', l.quantity) order by l.created_at, l.id), '[]'::jsonb)
                      from (select i.id, i.created_at, i.item_name, i.quantity
                              from order_items i join order_parts p on p.id = i.part_id
                             where p.order_id = o.id and item_shown(i.cancelled_at, o.cancelled_at is not null)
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
       where i.part_id = p.id and item_shown(i.cancelled_at, p.status_code = 'cancelled')), '[]'::jsonb),
    'item_count', coalesce((
      select sum(i.quantity) from order_items i
       where i.part_id = p.id and item_shown(i.cancelled_at, p.status_code = 'cancelled')), 0),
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
                                                  'cancelled', 'rejected')),
           'item_count', coalesce((select sum(i.quantity) from order_items i
                                    where i.part_id = p.id and item_shown(i.cancelled_at, p.status_code = 'cancelled')), 0),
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
