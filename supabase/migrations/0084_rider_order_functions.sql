-- 0084: the platform rider's two server functions.
--
-- A rider can read order_parts rows assigned to them (0017) but not orders or
-- users, so the customer's name, phone, address line and the cash to collect
-- can only come from security-definer output. Writes go the same way the
-- vendor's do (0058): one insert into order_events, so the trigger from 0026
-- validates the step and moves the part, and 0060 writes the ledger on the
-- delivered event. delivery_platform already lets role 'rider' set picked_up,
-- on_the_way and delivered (0005), so no policy and no step row changes here.
--
-- rider_card_json(part) is the only place customer data leaves for a rider,
-- and the rider filter lives inside it: the part must be assigned to the
-- caller (rider_id = auth.uid()). Every path, the list and the action
-- included, goes through it, so the filter is written once. A part that is
-- not the caller's answers null, the same as a part that does not exist. The
-- conditions after the rider filter only narrow it: platform delivery, not
-- held (0025), caller still an approved rider.
--
-- cash_piasters is what the rider collects for this part's food: items minus
-- both discounts, the sum record_delivery_ledger (0028) writes as
-- cash_collected before any fee. It never carries the delivery fee. The fee is
-- its own field, the order's whole fee after its discount, collected once for
-- the order and not once per part: the ledger puts it on whichever part is
-- delivered first (rules-v1 Q5, 0060), and no card can know which, so no card
-- adds it to its cash. delivery_fee_collected is true once that has happened.
-- Across one order's cards the cash sums to the items total, and the fee is the
-- one extra amount, once.
--
-- Errors are P0001 with 'rider_order:<code>': not_signed_in, not_a_rider,
-- not_your_order, invalid_action, wrong_step.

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
    'customer_name', u.display_name,
    'customer_phone', coalesce(o.address_phone, u.phone),
    'address_line', o.address_line,
    'payment_method', o.payment_method,
    'items_piasters', p.items_total,
    'delivery_fee_piasters', o.delivery_fee_total - coalesce(o.delivery_discount, 0),
    'delivery_fee_collected', order_fee_ledgered(p.order_id),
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

-- my assigned parts that are not finished, oldest ready first
create or replace function rider_orders() returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := (select auth.uid());
begin
  if v_uid is null then
    raise exception 'rider_order:not_signed_in' using errcode = 'P0001';
  end if;
  if not exists (select 1 from user_roles ur where ur.user_id = v_uid
                  and ur.role = 'rider' and ur.status = 'approved') then
    raise exception 'rider_order:not_a_rider' using errcode = 'P0001';
  end if;
  return jsonb_build_object(
    'orders', coalesce((
      select jsonb_agg(rider_card_json(p.id) order by p.ready_at nulls last, p.created_at, p.id)
        from order_parts p
        join status_steps ss on ss.flow_code = p.flow_code and ss.code = p.status_code
       where p.rider_id = v_uid and not ss.is_terminal
         and rider_card_json(p.id) is not null), '[]'::jsonb),
    'server_time', now());
end;
$$;

create or replace function rider_order_action(p_part_id uuid, p_action text)
returns jsonb
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := (select auth.uid());
  v_part order_parts%rowtype;
  v_from text;
begin
  if v_uid is null then
    raise exception 'rider_order:not_signed_in' using errcode = 'P0001';
  end if;
  -- an unknown part and someone else's part answer alike: no id probing
  select * into v_part from order_parts where id = p_part_id for update;
  if not found or v_part.is_held or v_part.rider_id is distinct from v_uid
     or v_part.fulfilment <> 'delivery' or v_part.delivery_mode <> 'platform_riders' then
    raise exception 'rider_order:not_your_order' using errcode = 'P0001';
  end if;
  if not exists (select 1 from user_roles ur where ur.user_id = v_uid
                  and ur.role = 'rider' and ur.status = 'approved') then
    raise exception 'rider_order:not_a_rider' using errcode = 'P0001';
  end if;
  if p_action is null or p_action not in ('picked_up', 'on_the_way', 'delivered') then
    raise exception 'rider_order:invalid_action' using errcode = 'P0001';
  end if;
  v_from := case p_action
    when 'picked_up'  then 'ready'
    when 'on_the_way' then 'picked_up'
    when 'delivered'  then 'on_the_way'
  end;
  if v_part.status_code <> v_from then
    raise exception 'rider_order:wrong_step' using errcode = 'P0001';
  end if;

  insert into order_events (order_id, part_id, status_code, actor_id, actor_role)
  values (v_part.order_id, p_part_id, p_action, v_uid, 'rider');

  -- after a delivered event the part is final and the card would be the
  -- caller's still (rider_id unchanged), so the answer is the card as it is
  return rider_card_json(p_part_id);
end;
$$;

revoke execute on function rider_card_json(uuid) from public, anon;
revoke execute on function rider_orders() from public, anon;
revoke execute on function rider_order_action(uuid, text) from public, anon;
grant execute on function rider_card_json(uuid) to authenticated;
grant execute on function rider_orders() to authenticated;
grant execute on function rider_order_action(uuid, text) to authenticated;
