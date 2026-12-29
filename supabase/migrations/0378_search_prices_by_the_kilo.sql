-- 0378: search prices a weighed item by the kilo.
--
-- 0078's search took the cheapest variant's price. A weighed item's variant is
-- the row a line points at, priced zero (0373 writes it that way, and the
-- dashboard's add form sends 0), so the supermarket's rice read "0.00 EGP" on
-- the search card - the one customer surface that still did its own arithmetic
-- after the catalog and the cart stopped (reviewer fault A1).
--
-- So a weighed item is priced at its kilo price, the row says that is what the
-- number is (sold_by_weight), and an item with no usable kilo price is not
-- offered at all: a card cannot print a price nobody can charge.
--
-- The body is 0159's (0078's with the test-vendor filter on the vendor), not
-- 0078's: re-issuing an older body is how an earlier fix disappears, which is
-- exactly what happened on the first draft of this file - the suite caught it
-- in 115_test_vendors_hidden. The return type gained a column, so the function
-- is dropped and recreated; everything else is unchanged.

drop function if exists search_dishes(text, boolean, int);

create or replace function search_dishes(
  p_query text,
  p_open_only boolean default false,
  p_limit int default 30
)
returns table (
  item_id uuid,
  variant_id uuid,
  vendor_id uuid,
  item_name jsonb,
  vendor_name jsonb,
  price bigint,
  is_open boolean,
  sold_by_weight boolean
)
language sql stable security definer set search_path = public, pg_temp as $$
  with q as (
    select search_norm(trim(p_query)) as norm
  ),
  words as (
    select w from q, regexp_split_to_table(q.norm, '\s+') w where w <> ''
  ),
  cheapest as (
    -- one row per item: its cheapest variant that can be bought
    select distinct on (v.item_id) v.item_id, v.id as variant_id, v.price
      from item_variants v
     where v.is_available
     order by v.item_id, v.price, v.sort_order
  ),
  found as (
    select i.id as item_id, c.variant_id, i.vendor_id, i.name as item_name,
           vd.name as vendor_name,
           -- a weighed item is charged by the kilo, and its variant price is
           -- not a price at all
           case when coalesce(i.sold_by_weight, false) then i.price_per_kg
                else c.price end as price,
           coalesce(i.sold_by_weight, false) as sold_by_weight,
           vendor_is_open(vd.id) as is_open,
           search_norm(coalesce(i.name ->> 'en', '') || ' ' || coalesce(i.name ->> 'ar', ''))
             as dish_text,
           search_norm(coalesce(vd.name ->> 'en', '') || ' ' || coalesce(vd.name ->> 'ar', '') || ' '
             || coalesce(cat.name ->> 'en', '') || ' ' || coalesce(cat.name ->> 'ar', ''))
             as other_text
      from items i
      join vendors vd on vd.id = i.vendor_id and vd.status = 'active'
       -- 0159's rule, kept: a test or demo vendor never reaches a customer
       and not vd.is_test
      join cheapest c on c.item_id = i.id
      left join categories cat on cat.id = i.category_id
     where i.is_available and i.deleted_at is null
       -- a weighed item with no kilo price cannot be sold, so it is not
       -- offered: a card showing zero is the defect this file ends
       and (not coalesce(i.sold_by_weight, false)
            or coalesce(i.price_per_kg, 0) > 0)
  )
  select f.item_id, f.variant_id, f.vendor_id, f.item_name, f.vendor_name,
         f.price, f.is_open, f.sold_by_weight
    from found f, q
   where length(q.norm) >= 2
     and (not p_open_only or f.is_open)
     and not exists (
       select 1 from words w
        where strpos(f.dish_text || ' ' || f.other_text, w.w) = 0)
   -- dishes whose own name starts with the typed text first, then other
   -- name matches, open vendors before closed ones, then cheaper first
   order by (f.dish_text like q.norm || '%') desc,
            (strpos(f.dish_text, q.norm) > 0) desc,
            f.is_open desc, f.price, f.item_id
   limit least(greatest(coalesce(p_limit, 30), 1), 50)
$$;
revoke execute on function search_dishes(text, boolean, int) from public;
grant execute on function search_dishes(text, boolean, int) to anon, authenticated;
