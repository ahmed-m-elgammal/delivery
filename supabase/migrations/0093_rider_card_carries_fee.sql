-- 0093: one part carries the order's delivery fee, and the card says which.
--
-- 0084:19-27 states the rule and the code followed it: cash_piasters is per
-- part and never carries the fee, delivery_fee_piasters is the order's fee and
-- the ledger writes it once, on whichever part is delivered first (0028:211-216
-- adds it only `if not v_fee_written`), "and no card can know which, so no card
-- adds it to its cash". The rider client broke that rule instead: it added the
-- order's fee to every uncollected part, so one rider holding two parts of one
-- order saw the fee on both screens and one of them was wrong.
--
-- The client cannot fix it alone because the answer is per part and the input
-- is per part. So the card gains one field:
--
--   carries_delivery_fee  true when the fee is not yet collected AND this part
--                         is the earliest part of its order whose status step
--                         is not terminal, ordered ready_at, created_at, id -
--                         the order rider_orders already lists them in. That is
--                         the part that carries the fee if it is delivered
--                         first. Once the fee is written every card answers
--                         false, and delivery_fee_collected says why.
--
-- Nothing else in the card changes: cash_piasters stays per part and fee-free,
-- the fee fields stay order-level, and the rider filter stays where 0084 put
-- it. Grants carry over from 0084 (create or replace keeps them).
--
-- The flag is a prediction, not a record: the ledger still decides at the
-- delivered event. It answers "is this the part that would carry it", which is
-- what a rider reading two cards needs, and it stops being true the moment the
-- fee is ledgered.
--
-- What a rider sees, and what will look like a bug to anyone who watches it:
-- the flag MOVES. It sits on the earliest part whose step is not terminal, so
-- when that part finishes the flag appears on the next one, and the fee with it
-- if it has not been ledgered by then. Two parts, delivered one after the other
-- with a fee written at the first: card A carries it before delivery, card B
-- carries it never, because the fee was written at A. That is correct. It is
-- also the one behaviour worth writing down, because a reviewer watching two
-- cards swap a figure will otherwise read it as instability rather than as the
-- rule.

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
    'carries_delivery_fee',
      not order_fee_ledgered(p.order_id)
      and p.id = (
        select p2.id
          from order_parts p2
          join status_steps ss2
            on ss2.flow_code = p2.flow_code and ss2.code = p2.status_code
         where p2.order_id = p.order_id
           and not ss2.is_terminal
         order by p2.ready_at, p2.created_at, p2.id
         limit 1),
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
