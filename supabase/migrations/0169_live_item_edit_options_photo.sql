-- 0169: a live item can be given choices and a photo, through the same
-- approval queue as a price.
--
-- Extends the live-edit path from 0118 (which added needs_preparation to
-- 0116's rename, move and archive) with two keys, so nothing new has to be
-- approved by a different route:
--   option_groups?: [ ... ]   -- see 0167 for the shape
--   photo_ref?: string|null   -- a stored menu photo key, or null to clear it
--
-- Everything 0118 does is unchanged, including the rule that an archive stands
-- alone. Options and a photo are additive, so they may arrive in the same row
-- as a rename or a price.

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
             or v_p ? 'needs_preparation'
             or v_p ? 'option_groups' or v_p ? 'photo_ref')
     or (v_p ? 'variants' and jsonb_typeof(v_p -> 'variants') is distinct from 'array')
     or (v_p ? 'is_available' and jsonb_typeof(v_p -> 'is_available') is distinct from 'boolean')
     or (v_p ? 'needs_preparation'
         and jsonb_typeof(v_p -> 'needs_preparation') is distinct from 'boolean') then
    raise exception 'live edit needs a name, category, variants, option_groups, photo_ref, is_available, needs_preparation or archive'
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

  -- the item's choices, replaced as a set (0167 validates and writes them).
  -- Options carry prices, so they ride the same approval as a price change.
  if v_p ? 'option_groups' then
    perform apply_item_option_groups(p_edit.vendor_id, p_edit.item_id, v_p -> 'option_groups');
  end if;

  -- the item's photo, as the gateway's stored key. Null clears it.
  if v_p ? 'photo_ref' then
    if jsonb_typeof(v_p -> 'photo_ref') not in ('string', 'null')
       or not menu_photo_key_of_vendor(v_p ->> 'photo_ref', p_edit.vendor_id) then
      raise exception 'photo_ref must be a stored menu photo key' using errcode = '22023';
    end if;
    update items set image_key = v_p ->> 'photo_ref' where id = p_edit.item_id;
  end if;
end $$;
