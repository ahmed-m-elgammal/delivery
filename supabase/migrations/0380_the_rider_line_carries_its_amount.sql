-- 0380: the rider's line carries the amount it was bought at.
--
-- A supermarket can sell by the kilo (0369 to 0378): the customer picks an
-- amount, the cart prices it, and `order_items.ordered_grams` records what was
-- bought - the amount times the quantity. The customer's own order read carries
-- it (orders gateway) and nothing on the rider's card did: `rider_card_json`'s
-- 'lines' object held the name, the variant, the note and the quantity, so the
-- rider holding two bags of the same shop's rice, one 500 g and one a kilo, read
-- "1 x Egyptian rice" on both. He picks the bag at the counter and hands it over
-- at the door; the amount has to be on the line he reads.
--
-- Only the read changes. `ordered_grams` is written by the placement path
-- (0371) and this function is the reader; no column, no money, no fee, no
-- settlement is touched here. Null stays null: a line sold by the piece has no
-- amount, and the card draws nothing rather than a zero.
--
-- The rest of the body is 0356's, byte for byte, because a `create or replace`
-- carries the whole function: the identity, the note, the slot, the pins, the
-- door details and the cash figures are untouched.

create or replace function rider_card_json(p_part_id uuid) returns jsonb
language sql stable security definer set search_path = public, pg_temp as $$
  select jsonb_build_object(
    'part_id', p.id,
    'number', order_code(p.order_id),
    -- what the customer asked for on the whole order (0232). The rider is the
    -- side that meets the customer, so the request he is asked about at the
    -- door has to be on his card. A line's own note is in 'lines' already
    -- (0084); this is the order-level one, blank read as null (0234).
    'note', nullif(btrim(o.note), ''),
    -- the order this bag belongs to (0161). Without it the app could not put
    -- one order's two bags on one job card: it only ever got part ids, and a
    -- two-bag order came back as two separate jobs.
    'order_id', o.id,
    -- the order's headline step, the least advanced bag still open (0161).
    -- Computed here, from status_steps.position, because the order of the
    -- steps is data (rule 6) and must never be hardcoded in the app.
    'order_status', coalesce((
      select p2.status_code
        from order_parts p2
        join status_steps ss2
          on ss2.flow_code = p2.flow_code and ss2.code = p2.status_code
       where p2.order_id = p.order_id
         and p2.rider_id = p.rider_id
         and p2.fulfilment = 'delivery'
         and p2.delivery_mode = 'platform_riders'
         and not p2.is_held
         and not ss2.is_terminal
       order by ss2.position, p2.id
       limit 1), p.status_code),
    -- what this rider asks for at the door for the whole order (0161): every
    -- bag of it he is still carrying, plus the order's one delivery fee
    -- unless the ledger already wrote it (0028). It shrinks as bags are
    -- delivered, which is exactly the figure he collects next, and it is the
    -- same formula rider_pool_card_json used before the claim (0131).
    'order_cash_piasters',
      coalesce((
        select sum(p2.items_total - coalesce(p2.vendor_discount, 0)
                   - coalesce(p2.promo_discount, 0))
          from order_parts p2
          join status_steps ss2
            on ss2.flow_code = p2.flow_code and ss2.code = p2.status_code
         where p2.order_id = p.order_id
           and p2.rider_id = p.rider_id
           and p2.fulfilment = 'delivery'
           and p2.delivery_mode = 'platform_riders'
           and not p2.is_held
           and not ss2.is_terminal), 0)
      + case when order_fee_ledgered(p.order_id) then 0
             else o.delivery_fee_total - coalesce(o.delivery_discount, 0) end,
    'status', p.status_code,
    'ready_at', p.ready_at,
    'scheduled_for', o.scheduled_for,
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
    -- the four parts of the door (0156). Null on every order placed before
    -- that migration and on any customer who left them blank, so the card
    -- falls back to the line alone.
    'address_floor', o.address_floor,
    'address_apartment', o.address_apartment,
    'address_landmark', o.address_landmark,
    'address_note', o.address_note,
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
               'quantity', i.quantity,
               -- the amount a weighed line was bought at (0369). Without it
               -- the card told a rider collecting 500 g and one collecting a
               -- kilo the same thing: "1 x Egyptian rice".
               'ordered_grams', i.ordered_grams) order by i.created_at, i.id)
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
