-- 0154: the rider's card carries the pins, so he can route instead of reading
-- a street name off the screen and finding it himself.
--
-- The addresses were already on the card as text (0101: branch_address,
-- address_line) and the coordinates were already in the database:
-- vendor_branches.location (0003:50) and orders.address_location, written when
-- the order is placed (0035:214). No client ever saw them, so every rider
-- navigated by hand. This sends them, as {lat, lon} in decimal degrees, the
-- same shape the admin board already uses for an order's location (0098:86).
--
-- Where the pin is allowed to be is the whole point of this migration.
--
--   branch_location    The vendor's branch. vendor_branches is readable by
--                      every signed-in account, so this coordinate is not a
--                      secret and withholding it protects nothing.
--   customer_location  The customer's dropped pin. It is only ever built here,
--                      inside rider_card_json, which is the one function that
--                      already refuses a part unless it is the caller's own
--                      (p.rider_id = auth.uid()), belongs to a platform-rider
--                      delivery, is not held, and the caller is an approved
--                      rider. Nothing else in this migration widens who can
--                      read orders.address_location: no column is added to
--                      order_parts, rider_pool_card_json is untouched (it is
--                      the card every online rider reads, and it carries no
--                      customer address at all), and no new function, view or
--                      policy is introduced. The pool must not learn where the
--                      customer lives.
--
-- A pin is sent only while the part is still open. rider_card_json keeps
-- answering after delivery, because rider_id stays on the part, and a precise
-- pin for every past delivery is more exposure than the job needs: the rider
-- has no reason to route to a door he already knocked on. The open/closed test
-- asks status_steps whether this part's step is terminal, rather than naming
-- delivered, cancelled or rejected here. Status is data (0005), and a list of
-- codes in a function would silently start sending the pin again the day a new
-- terminal step is added.
--
-- NULL is not zero and not a pin at (0, 0). A branch with no location, an order
-- placed without a pin, and a part that has finished all send null, and the
-- client keeps the text address and offers a text search instead of a route.
--
-- The rest of the card is 0101 unchanged: the fee placement, the cash figure,
-- the held and role gates. Only the two fields are added.

create or replace function rider_card_json(p_part_id uuid) returns jsonb
language sql stable security definer set search_path = public, pg_temp as $$
  select jsonb_build_object(
    'part_id', p.id,
    'number', order_code(p.order_id),
    'status', p.status_code,
    'ready_at', p.ready_at,
    'placed_at', p.created_at,
    'vendor_name_ar', v.name ->> 'ar',
    'vendor_name_en', coalesce(v.name ->> 'en', v.name ->> 'ar'),
    'branch_name', b.name,
    'branch_address', b.address,
    'branch_phones', coalesce(to_jsonb(b.phones), '[]'::jsonb),
    'branch_location',
      case when b.location is null then null
           else jsonb_build_object('lat', st_y(b.location::geometry),
                                   'lon', st_x(b.location::geometry)) end,
    'customer_name', u.display_name,
    'customer_phone', coalesce(o.address_phone, u.phone),
    'address_line', o.address_line,
    -- the customer's pin, while the part is still the rider's to run
    'customer_location',
      case when o.address_location is null then null
           when coalesce((select ss.is_terminal
                            from status_steps ss
                           where ss.flow_code = p.flow_code
                             and ss.code = p.status_code), false) then null
           else jsonb_build_object('lat', st_y(o.address_location::geometry),
                                   'lon', st_x(o.address_location::geometry)) end,
    'payment_method', o.payment_method,
    'items_piasters', p.items_total,
    'delivery_fee_piasters', o.delivery_fee_total - coalesce(o.delivery_discount, 0),
    'delivery_fee_collected', order_fee_ledgered(p.order_id),
    'other_parts_in_flight', exists (
      select 1
        from order_parts p2
        join status_steps ss2
          on ss2.flow_code = p2.flow_code and ss2.code = p2.status_code
       where p2.order_id = p.order_id
         and p2.id <> p.id
         and p2.fulfilment = 'delivery'
         and p2.delivery_mode = 'platform_riders'
         and ss2.kind = 'normal'
         and not ss2.is_terminal),
    'cash_to_collect_piasters',
      case
        when order_fee_ledgered(p.order_id) then
          p.items_total - coalesce(p.vendor_discount, 0)
            - coalesce(p.promo_discount, 0)
        when exists (
          select 1
            from order_parts p2
            join status_steps ss2
              on ss2.flow_code = p2.flow_code and ss2.code = p2.status_code
           where p2.order_id = p.order_id
             and p2.id <> p.id
             and p2.fulfilment = 'delivery'
             and p2.delivery_mode = 'platform_riders'
             and ss2.kind = 'normal'
             and not ss2.is_terminal) then null
        else
          p.items_total - coalesce(p.vendor_discount, 0)
            - coalesce(p.promo_discount, 0)
            + o.delivery_fee_total - coalesce(o.delivery_discount, 0)
      end,
    'cash_piasters', p.items_total - coalesce(p.vendor_discount, 0)
      - coalesce(p.promo_discount, 0),
    'lines', coalesce((
      select jsonb_agg(jsonb_build_object(
               'name_ar', i.item_name ->> 'ar',
               'name_en', coalesce(i.item_name ->> 'en', i.item_name ->> 'ar'),
               'variant_ar', i.variant_label ->> 'ar',
               'variant_en', coalesce(i.variant_label ->> 'en', i.variant_label ->> 'ar'),
               'note', i.note,
               'quantity', i.quantity) order by i.created_at, i.id)
        from order_items i
       where i.part_id = p.id and i.cancelled_at is null), '[]'::jsonb),
    'server_time', now())
  from order_parts p
  join orders o on o.id = p.order_id
  join vendors v on v.id = p.vendor_id
  left join vendor_branches b on b.id = p.branch_id
  left join users u on u.id = o.customer_id
  where p.id = p_part_id
    and p.rider_id = (select auth.uid())
    and p.fulfilment = 'delivery' and p.delivery_mode = 'platform_riders'
    and not p.is_held
    and exists (select 1 from user_roles ur
                 where ur.user_id = (select auth.uid())
                   and ur.role = 'rider' and ur.status = 'approved')
$$;
