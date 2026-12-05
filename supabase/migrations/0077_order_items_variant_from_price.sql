-- 0077: a line with no recorded variant label can still find its variant.
--
-- 0076 matched a line to its variant on the label alone
-- (`v.label is not distinct from p_label`). A line whose label was never
-- recorded has a null label, and null is distinct from every variant's label,
-- so those lines never matched, even when exactly one variant of the item
-- carries the line's own unit price. "Order again" then had nothing to put in
-- the cart, and the customer saw a greyed button with no reason on an order
-- that is still on the menu.
--
-- So: keep the label match for a line that has a label, and for a line
-- without one use the price, but only when the price names exactly one
-- variant. Two variants at the same price is a real ambiguity, and the app
-- must not guess which one was bought; that line keeps variant_id null and
-- the card says why instead.

create or replace function order_items_find_variant(
  p_item uuid, p_label jsonb, p_price bigint
) returns uuid
language sql stable as $$
  with candidates as (
    select v.id, v.label, v.price, v.sort_order, v.created_at
      from item_variants v
     where v.item_id = p_item
  ),
  labelled as (
    select id
      from candidates
     where p_label is not null
       and label is not distinct from p_label
     order by (price = p_price) desc, sort_order, created_at
     limit 1
  ),
  priced as (
    select id from candidates where price = p_price
  )
  select case
           when p_label is not null then (select id from labelled)
           when (select count(*) from priced) = 1 then (select id from priced)
           else null
         end;
$$;

-- The same lookup fills the lines that already exist, which is every line
-- 0076 left null because its label was missing. Idempotent: a line that still
-- cannot be matched keeps variant_id null.
update order_items i
   set variant_id = order_items_find_variant(i.item_id, i.variant_label, i.unit_price)
 where i.variant_id is null
   and i.item_id is not null;
