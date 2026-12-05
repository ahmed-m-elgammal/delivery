-- 0101: the rider card says how much cash it can promise, and when it cannot.
--
-- 0084:19-27 states the rule and the code followed it: cash_piasters is per
-- part and never carries the fee, delivery_fee_piasters is the order's fee and
-- the ledger writes it once, on whichever part is delivered first (0028:211-216
-- adds it only `if not v_fee_written`, and 0028:253 sets it after the first
-- write), "and no card can know which, so no card adds it to its cash". The
-- rider client broke that rule instead: it added the order's fee to every
-- uncollected part, so one rider holding two parts of one order saw the fee on
-- both screens and one of them was wrong.
--
-- cash_to_collect_piasters is the only place the fee's placement is expressed.
-- A client that adds cash plus fee itself is the bug this replaces: do not give
-- the fee a second sender.
--
-- This migration does NOT change which part carries the fee, and it is not a
-- money-rules change. The ledger is untouched: the first delivered part still
-- carries the fee, written once per order, as 0024 and 0028 already do (and as
-- supabase/tests/014_ledger_fee_once.sql:15 already asserts). The card is
-- changed to tell the truth about that rule.
--
-- Why the card cannot name the carrier: the ledger decides at the delivered
-- event (0060:25-50 is the only caller), in delivery order, and a part can be
-- delivered, or cancelled, in either order. A rule that names the carrier at
-- read time (earliest ready, say) disagrees with the ledger when the other part
-- is delivered first, and it loses the fee when the earlier part is cancelled
-- after a later one was delivered. Fixing that would need a fee write at
-- cancel time, which is a money-rules change and is deliberately not done here.
--
-- So the card gains two fields, computed here so the client does no sums:
--
--   other_parts_in_flight     another platform delivery part of the same order
--                             is on a normal step that is not final. A held
--                             part counts: it can be released and delivered.
--                             A cancelled or rejected part does not (its step
--                             kind is not normal), and neither does a delivered
--                             one.
--   cash_to_collect_piasters  what this part's rider collects at the door, or
--                             NULL when the server cannot know yet:
--                               fee already ledgered          this part's cash
--                               not ledgered, other parts     NULL: whichever
--                                 in flight                   part is delivered
--                                                             first carries the
--                                                             fee
--                               not ledgered, no other part   this part's cash
--                                 in flight                   plus the fee: it
--                                                             is the only part
--                                                             left to deliver
--
-- NULL is not zero. A client must show "the fee goes with the first part
-- delivered" and never a figure for it. The fee fields stay order-level and
-- cash_piasters stays per part and fee-free. Grants carry over from 0084
-- (create or replace keeps them).
--
-- The "only part left" case is exact: a part that is delivered writes the fee
-- if it is not ledgered (0028), a cancelled part writes nothing, a rejected part
-- writes refusal_fee (which makes the fee ledgered). So with no other part in
-- flight and the fee not ledgered, this part's delivery is the one that writes
-- it.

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
