-- 0381: the shop's card carries the amount a weighed line was bought at.
--
-- 0380 puts the amount on the rider's line. The other side that handles the
-- goods is the shop: a supermarket packs 500 g against a kilo at the counter
-- from the order card on its dashboard, and that card is `vendor_card_json`
-- (0356, reached through `vendor_board_card`, which is its guard). Its 'lines'
-- object held the name, the quantity and the line's note, so the packer could
-- not see the amount either.
--
-- Only the read changes: `ordered_grams` is written by placement (0371), no
-- column is added, and nothing about the money, the prep time or the board's
-- steps moves. Null stays null for a line sold by the piece.
--
-- The rest of the body is 0356's, byte for byte, because a `create or replace`
-- carries the whole function.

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
    'scheduled_for', o.scheduled_for,
    'placed_at', p.created_at,
    'accept_deadline_at', case when p.status_code = 'placed'
      then coalesce(p.release_at, p.created_at)
           + make_interval(mins => coalesce(setting_num('vendor_alert_min'), 2)::int)
      end,
    'accepted_at', p.accepted_at,
    'prep_minutes', p.prep_time_min,
    'area', o.address_line,
    -- what the customer asked for, in their own words: the whole order's
    -- request (0232) and each line's (0006). The kitchen is the side that has
    -- to read it, and until now no vendor screen carried it.
    'note', nullif(btrim(o.note), ''),
    'customer_name', u.display_name,
    'customer_phone', coalesce(o.address_phone, u.phone),
    'lines', coalesce((
      select jsonb_agg(jsonb_build_object(
               'name_ar', i.item_name ->> 'ar',
               'name_en', coalesce(i.item_name ->> 'en', i.item_name ->> 'ar'),
               'quantity', i.quantity,
               'note', nullif(btrim(i.note), ''),
               -- the amount a weighed line was bought at (0369): the shop
               -- packing 500 g against 1 kg reads it on the card it works
               -- from, not only on the customer's
               'ordered_grams', i.ordered_grams) order by i.created_at, i.id)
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
