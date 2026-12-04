-- 0076: an order line remembers which variant was bought, so "Order again"
-- can put the same thing back in the cart.
--
-- order_items kept the item and a copy of the variant label and price, but not
-- the variant id, and the cart is keyed by variant id. place_order copies the
-- label and price straight from item_variants, so the variant can be found
-- again from them. A before-insert trigger does that at order time (the large
-- place_order function stays as it is), and the same lookup fills the lines
-- that already exist. A line with no match keeps variant_id null; the app then
-- offers no reorder for it.

alter table order_items
  add column if not exists variant_id uuid references item_variants (id) on delete set null;

create or replace function order_items_find_variant(
  p_item uuid, p_label jsonb, p_price bigint
) returns uuid
language sql stable as $$
  select v.id
    from item_variants v
   where v.item_id = p_item and v.label is not distinct from p_label
   order by (v.price = p_price) desc, v.sort_order, v.created_at
   limit 1
$$;

create or replace function order_items_set_variant() returns trigger
language plpgsql as $$
begin
  if new.variant_id is null and new.item_id is not null then
    new.variant_id := order_items_find_variant(new.item_id, new.variant_label, new.unit_price);
  end if;
  return new;
end;
$$;

drop trigger if exists order_items_variant on order_items;
create trigger order_items_variant before insert on order_items
  for each row execute function order_items_set_variant();

update order_items
   set variant_id = order_items_find_variant(item_id, variant_label, unit_price)
 where variant_id is null and item_id is not null;
