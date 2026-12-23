-- 0268: the rider's card carries no cash figure at all on a prepaid order.
--
-- QA, 21 Dec 2026, item E. 0249 zeroed cash_to_collect_piasters and added
-- collects_at_door, but left order_cash_piasters and the per-bag cash_piasters at
-- full value, and the rider's job card reads the per-bag one. So the rule "no
-- amount on a prepaid order" was being kept only by the screen work in flight.
-- The server now says it on every cash number the card has, which is the only
-- place it can be said once.
--
-- The body is 0249's with those two figures wrapped in the door flag. Nothing
-- else changes: the fee, the pins, the address and the lines are byte for byte
-- 0249, so a reader can diff the two files and see the two expressions.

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
      -- a prepaid order collects nothing at the door for the whole order either.
      -- 0249 zeroed cash_to_collect_piasters and left this at full value, and the
      -- rider's job card reads the per-bag figure below, so the rule has to hold
      -- on every cash number the card carries and not only on one of them.
      case when not method_collects_at_door(o.payment_method) then 0 else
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
             else o.delivery_fee_total - coalesce(o.delivery_discount, 0) end end,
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
    'collects_at_door', method_collects_at_door(o.payment_method),
    'cash_to_collect_piasters',
      -- a prepaid order has nothing to collect at the door: the customer already
      -- sent the money, and telling the rider a figure is telling him to ask for
      -- money that has arrived. Zero, not null: null means "the server cannot
      -- say yet", which is a different sentence on the screen.
      case
        when not method_collects_at_door(o.payment_method) then 0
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
    'cash_piasters',
      case when not method_collects_at_door(o.payment_method) then 0
           else p.items_total - coalesce(p.vendor_discount, 0)
                - coalesce(p.promo_discount, 0) end,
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


-- The same rule on the payload a rider sees BEFORE he claims the bag.
-- rider_pool_card_json (0131) sent no flag at all, so the offers list still
-- printed a cash figure for an order that was already paid. Same function, same
-- answer, so there is one rule in the codebase and not two.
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
    -- the same rule as the card (0268): an order paid by wallet collects nothing
    -- at the door, so the pool the rider decides on carries no cash figure and
    -- says why. The flag is here as well as on the card so a screen never has to
    -- infer it from a zero.
    'payment_method', o.payment_method,
    'collects_at_door', method_collects_at_door(o.payment_method),
    'cash_piasters',
      case when not method_collects_at_door(o.payment_method) then 0
           else coalesce((select sum(w.items_total - coalesce(w.vendor_discount, 0)
                                      - coalesce(w.promo_discount, 0)) from w), 0)
                + case when order_fee_ledgered(o.id) then 0
                       else o.delivery_fee_total - coalesce(o.delivery_discount, 0) end
      end,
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

