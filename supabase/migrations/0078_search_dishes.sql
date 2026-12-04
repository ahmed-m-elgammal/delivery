-- 0078: dish search for the customer app. One RPC finds dishes across active
-- vendors by name (English or Arabic), by vendor name or by category name, and
-- says whether the vendor is open now.
--
-- Matching is on a normalised form: lower case, Arabic marks and tatweel
-- removed, alef variants folded to alef, alef maqsura to ya, ta marbuta to ha.
-- So "بيتزا" finds "بِيتزا", and "كشرى" finds "كشري". Every word typed must
-- appear in the dish name, vendor name or category name. Typo tolerance beyond
-- that would need an extension, so it is left out.

create or replace function search_norm(p_text text)
returns text
language sql immutable parallel safe as $$
  select translate(
    lower(regexp_replace(coalesce(p_text, ''), E'[\\u064B-\\u065F\\u0670\\u0640]', '', 'g')),
    'أإآٱىة', 'اااايه')
$$;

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
  is_open boolean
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
           vd.name as vendor_name, c.price,
           vendor_is_open(vd.id) as is_open,
           search_norm(coalesce(i.name ->> 'en', '') || ' ' || coalesce(i.name ->> 'ar', ''))
             as dish_text,
           search_norm(coalesce(vd.name ->> 'en', '') || ' ' || coalesce(vd.name ->> 'ar', '') || ' '
             || coalesce(cat.name ->> 'en', '') || ' ' || coalesce(cat.name ->> 'ar', ''))
             as other_text
      from items i
      join vendors vd on vd.id = i.vendor_id and vd.status = 'active'
      join cheapest c on c.item_id = i.id
      left join categories cat on cat.id = i.category_id
     where i.is_available and i.deleted_at is null
  )
  select f.item_id, f.variant_id, f.vendor_id, f.item_name, f.vendor_name, f.price, f.is_open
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
