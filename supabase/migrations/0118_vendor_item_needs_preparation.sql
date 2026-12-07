-- 0118: the vendor says which products need preparation (rules-v1 Q48).
--
-- Q48 is [AGREED]: what needs preparation is set by the vendor per product. The
-- column has been there since 0004 and only the refund rule read it (Q53: a
-- product that needs preparation is the non-returnable one). A vendor could not
-- reach it: vendor_menu_page did not return it, a live edit did not accept it,
-- and a new item took the default (true) because nothing passed it.
--
-- What changes, and only this:
--
-- 1. vendor_menu_page returns the flag beside is_available, so the menu screens
--    can show it without a second read.
-- 2. apply_live_item_edit accepts needs_preparation in the proposed jsonb of a
--    live item. It rides the same item_edits queue as a rename (0116), because
--    AGENTS.md rule 6 puts every vendor menu edit behind admin approval and the
--    flag decides money on a refusal (Q53). Stock stays the one instant switch
--    (0052), and this is not stock.
--
-- Proposed shape for a live item now:
--   { is_available?: bool, needs_preparation?: bool,
--     variants?: [ { id: uuid, price?: piasters, is_available?: bool } ],
--     name?: { ar?: text, en?: text },
--     category_id?: uuid,
--     archive?: true }
--
-- Nothing here changes an order: 0119 is the migration that reads the flag when
-- an order is placed.

drop function if exists vendor_menu_page(uuid, uuid, text, int, uuid, int);

create or replace function vendor_menu_page(
  p_vendor_id uuid,
  p_category_id uuid default null,
  p_query text default null,
  p_after_sort int default null,
  p_after_id uuid default null,
  p_limit int default 8
) returns table (
  id uuid, category_id uuid, name jsonb, is_available boolean,
  needs_preparation boolean, sort_order int,
  variants jsonb, has_pending_edit boolean, total bigint
)
language plpgsql stable set search_path = public as $$
declare
  v_key text := btrim(menu_search_key(p_query));
begin
  if not (is_vendor_member(p_vendor_id) or is_admin()) then
    raise exception 'vendor_menu_page:not_allowed' using errcode = '42501';
  end if;
  return query
  with filtered as (
    select i.id, i.category_id, i.name, i.is_available, i.needs_preparation,
           i.sort_order
      from items i
     where i.vendor_id = p_vendor_id
       and i.deleted_at is null
       and (p_category_id is null or i.category_id = p_category_id)
       and (v_key = ''
            or strpos(menu_search_key(i.name ->> 'ar'), v_key) > 0
            or strpos(menu_search_key(i.name ->> 'en'), v_key) > 0)
  ), counted as (select count(*) as n from filtered)
  select f.id, f.category_id, f.name, f.is_available, f.needs_preparation,
         f.sort_order,
         (select coalesce(jsonb_agg(jsonb_build_object(
                   'id', v.id, 'label', v.label, 'price', v.price, 'is_available', v.is_available)
                   order by v.sort_order, v.id), '[]'::jsonb)
            from item_variants v where v.item_id = f.id),
         exists (select 1 from item_edits e where e.item_id = f.id and e.status = 'pending'),
         (select n from counted)
    from filtered f
   where p_after_id is null or (f.sort_order, f.id) > (p_after_sort, p_after_id)
   order by f.sort_order, f.id
   limit greatest(1, least(coalesce(p_limit, 8), 50));
end $$;


create or replace function apply_live_item_edit(p_edit item_edits) returns void
language plpgsql set search_path = public as $$
declare
  v_p jsonb := p_edit.proposed;
  v_variant jsonb;
  v_id uuid;
  v_price bigint;
  v_avail boolean;
  v_name jsonb;
  v_ar text;
  v_en text;
  v_cat uuid;
begin
  if not exists (select 1 from items where id = p_edit.item_id
                   and vendor_id = p_edit.vendor_id and deleted_at is null) then
    raise exception 'live item not found' using errcode = 'P0002';
  end if;
  if jsonb_typeof(v_p) is distinct from 'object'
     or not (v_p ? 'variants' or v_p ? 'is_available' or v_p ? 'name'
             or v_p ? 'category_id' or v_p ? 'archive'
             or v_p ? 'needs_preparation')
     or (v_p ? 'variants' and jsonb_typeof(v_p -> 'variants') is distinct from 'array')
     or (v_p ? 'is_available' and jsonb_typeof(v_p -> 'is_available') is distinct from 'boolean')
     or (v_p ? 'needs_preparation'
         and jsonb_typeof(v_p -> 'needs_preparation') is distinct from 'boolean') then
    raise exception 'live edit needs a name, category, variants, is_available, needs_preparation or archive'
      using errcode = '22023';
  end if;

  if v_p ? 'archive' then
    if v_p -> 'archive' is distinct from 'true'::jsonb or (select count(*) from jsonb_object_keys(v_p)) <> 1 then
      raise exception 'archive must be true and stand alone' using errcode = '22023';
    end if;
    update items set deleted_at = now() where id = p_edit.item_id;
    return;
  end if;

  if v_p ? 'name' then
    v_name := v_p -> 'name';
    if jsonb_typeof(v_name) is distinct from 'object'
       or (v_name ? 'ar' and jsonb_typeof(v_name -> 'ar') is distinct from 'string')
       or (v_name ? 'en' and jsonb_typeof(v_name -> 'en') is distinct from 'string') then
      raise exception 'item name must be text in ar or en' using errcode = '22023';
    end if;
    v_ar := nullif(btrim(v_name ->> 'ar'), '');
    v_en := nullif(btrim(v_name ->> 'en'), '');
    if v_ar is null and v_en is null then
      raise exception 'item name cannot be blank' using errcode = '22023';
    end if;
    update items
       set name = jsonb_strip_nulls(jsonb_build_object('ar', v_ar, 'en', v_en))
     where id = p_edit.item_id;
  end if;

  if v_p ? 'category_id' then
    if jsonb_typeof(v_p -> 'category_id') is distinct from 'string'
       or (v_p ->> 'category_id') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
      raise exception 'category_id must be a category id' using errcode = '22023';
    end if;
    v_cat := (v_p ->> 'category_id')::uuid;
    if not exists (select 1 from categories
                    where id = v_cat and vendor_id = p_edit.vendor_id and is_active) then
      raise exception 'category does not belong to the vendor' using errcode = '22023';
    end if;
    update items set category_id = v_cat where id = p_edit.item_id;
  end if;

  for v_variant in select * from jsonb_array_elements(coalesce(v_p -> 'variants', '[]'::jsonb)) loop
    if jsonb_typeof(v_variant -> 'id') is distinct from 'string'
       or (v_variant ->> 'id') !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
      raise exception 'live edit variant needs an id' using errcode = '22023';
    end if;
    v_id := (v_variant ->> 'id')::uuid;
    if not exists (select 1 from item_variants where id = v_id and item_id = p_edit.item_id) then
      raise exception 'variant does not belong to the item' using errcode = '22023';
    end if;
    v_price := null;
    v_avail := null;
    if v_variant ? 'price' then
      if jsonb_typeof(v_variant -> 'price') is distinct from 'number'
         or (v_variant ->> 'price')::numeric <> trunc((v_variant ->> 'price')::numeric)
         or (v_variant ->> 'price')::numeric < 0 then
        raise exception 'variant price must be whole piasters, zero or more' using errcode = '22023';
      end if;
      v_price := (v_variant ->> 'price')::bigint;
    end if;
    if v_variant ? 'is_available' then
      if jsonb_typeof(v_variant -> 'is_available') is distinct from 'boolean' then
        raise exception 'variant availability must be true or false' using errcode = '22023';
      end if;
      v_avail := (v_variant ->> 'is_available')::boolean;
    end if;
    update item_variants
       set price = coalesce(v_price, price), is_available = coalesce(v_avail, is_available)
     where id = v_id;
  end loop;
  if v_p ? 'is_available' then
    update items set is_available = (v_p ->> 'is_available')::boolean where id = p_edit.item_id;
  end if;
  -- Q48: the vendor says which products need preparation. One switch, and Q53
  -- gives it its second job: a product that needs preparation is the
  -- non-returnable one in a refusal.
  if v_p ? 'needs_preparation' then
    update items set needs_preparation = (v_p ->> 'needs_preparation')::boolean
     where id = p_edit.item_id;
  end if;
end $$;


-- the dropped function took its grants with it: signed-in callers only, never
-- anonymous, and the helper is not callable at all
revoke execute on function apply_live_item_edit(item_edits) from public;
revoke execute on function vendor_menu_page(uuid, uuid, text, int, uuid, int) from public;
do $grants$ begin
  if exists (select 1 from pg_roles where rolname = 'anon') then
    revoke execute on function apply_live_item_edit(item_edits) from anon;
    revoke execute on function vendor_menu_page(uuid, uuid, text, int, uuid, int) from anon;
  end if;
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    revoke execute on function apply_live_item_edit(item_edits) from authenticated;
    grant execute on function vendor_menu_page(uuid, uuid, text, int, uuid, int) to authenticated;
  end if;
end $grants$;
