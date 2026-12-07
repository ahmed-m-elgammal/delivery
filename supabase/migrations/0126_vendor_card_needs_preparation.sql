-- 0126: the vendor card carries what the part needs (Q14, Q48).
--
-- 0119 accepts a part with nothing to prepare at placement, and 0123 lets the
-- rider collect it straight from accepted. The vendor's board had no way to see
-- either: the card showed accepted as preparing, offered markReady as the
-- primary button, and raised the prep-overdue chip after prep_time, so a vendor
-- was invited to press a step that had nothing to press and, once the rider had
-- the bag, got vendor_order:wrong_step in their face.
--
-- vendor_card_json now sends needs_preparation. The dashboard uses it to show
-- the no-prep state instead of markReady, and to keep the prep-overdue chip off
-- a part with nothing to prepare. Nothing else about the card changes.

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
       where i.part_id = p.id and item_shown(i.cancelled_at, p.status_code in ('cancelled', 'rejected'))), '[]'::jsonb),
    'item_count', coalesce((
      select sum(i.quantity) from order_items i
       where i.part_id = p.id and item_shown(i.cancelled_at, p.status_code in ('cancelled', 'rejected'))), 0),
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
