-- 0376: a live item can become a weighed one.
--
-- 0373 lets a NEW item be created sold by the kilo. The common case is the other
-- one: a supermarket's rice is already on its menu, priced per bag, and has to
-- become a weighed line. That travels the live-edit path (0169), which carried
-- name, category, variants, availability, preparation, options, photo and
-- archive, and refused a weight-only proposal outright ("live edit needs a
-- name, category, variants, ...").
--
-- Three keys join it, and they are read together:
--   sold_by_weight?: bool          -- false clears the weight entirely
--   price_per_kg?:   whole piasters
--   weight_options?: [ { grams: whole > 0 } ]  -- replaced as a set, in order
--
-- Only what moved has to be sent, the way every other live edit works: a
-- proposal carrying amounts and no kilo price keeps the kilo price the item
-- already has, and a proposal carrying neither keeps its amounts. What cannot
-- happen is an item going live weighed with no kilo price or no amounts - that
-- raises 22023 and the approval writes nothing, which is the same rule 0373
-- applies to a new item.
--
-- Everything 0169 does is unchanged, including archive standing alone.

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
  v_weighed boolean;
  v_kg bigint;
  v_amount jsonb;
  v_ord bigint;
begin
  if not exists (select 1 from items where id = p_edit.item_id
                   and vendor_id = p_edit.vendor_id and deleted_at is null) then
    raise exception 'live item not found' using errcode = 'P0002';
  end if;
  if jsonb_typeof(v_p) is distinct from 'object'
     or not (v_p ? 'variants' or v_p ? 'is_available' or v_p ? 'name'
             or v_p ? 'category_id' or v_p ? 'archive'
             or v_p ? 'needs_preparation'
             or v_p ? 'option_groups' or v_p ? 'photo_ref'
             or v_p ? 'sold_by_weight' or v_p ? 'price_per_kg'
             or v_p ? 'weight_options')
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
    -- the third door (QA): choices arriving on an item that is ALREADY weighed.
    -- The guard in the weight block below only runs when a weight key comes
    -- with the edit, so this is checked here, against the item's own state.
    -- The rule is the resulting state, not the direction of the edit: a weighed
    -- item never carries choices, because the resolver prices a weighed line by
    -- the kilo and adds nothing for them (reviewer fault A3).
    if jsonb_typeof(v_p -> 'option_groups') = 'array'
       and jsonb_array_length(v_p -> 'option_groups') > 0
       and (select sold_by_weight from items where id = p_edit.item_id) then
      raise exception 'a weighed item cannot carry choices' using errcode = '22023';
    end if;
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

  -- the weight, the same three keys a new item carries (0373). A weighed item
  -- that could not be sold is refused here rather than going live: the vendor
  -- would believe it worked and the customer would see a plain item at zero.
  if v_p ? 'sold_by_weight' or v_p ? 'price_per_kg' or v_p ? 'weight_options' then
    if v_p ? 'sold_by_weight'
       and jsonb_typeof(v_p -> 'sold_by_weight') is distinct from 'boolean' then
      raise exception 'sold_by_weight must be true or false' using errcode = '22023';
    end if;
    -- any weight key means the item is weighed, unless it is switched off
    v_weighed := coalesce((v_p ->> 'sold_by_weight')::boolean, true);
    if not v_weighed then
      update items set sold_by_weight = false, price_per_kg = null
       where id = p_edit.item_id;
      delete from weight_options where item_id = p_edit.item_id;
      return;
    end if;

    -- a weighed item cannot carry priced choices (reviewer fault A3): the
    -- resolver prices a weighed line by the kilo and adds nothing for choices,
    -- so a paid extra would be given away. 0373 refuses this on a new item;
    -- this is the same guard on the live-edit path, which is the common case -
    -- an item that already exists becoming weighed. An item that already has
    -- choices is refused too, not only one whose edit sends new ones.
    if (v_p ? 'option_groups'
        and jsonb_typeof(v_p -> 'option_groups') = 'array'
        and jsonb_array_length(v_p -> 'option_groups') > 0)
       or exists (select 1 from item_option_groups where item_id = p_edit.item_id) then
      raise exception 'a weighed item cannot carry choices' using errcode = '22023';
    end if;

    if v_p ? 'price_per_kg' then
      if jsonb_typeof(v_p -> 'price_per_kg') is distinct from 'number'
         or (v_p ->> 'price_per_kg')::numeric <> trunc((v_p ->> 'price_per_kg')::numeric)
         or (v_p ->> 'price_per_kg')::numeric <= 0 then
        raise exception 'a weighed item needs a whole price per kilo above zero'
          using errcode = '22023';
      end if;
      v_kg := (v_p ->> 'price_per_kg')::bigint;
    else
      select price_per_kg into v_kg from items where id = p_edit.item_id;
      if v_kg is null then
        raise exception 'a weighed item needs a whole price per kilo above zero'
          using errcode = '22023';
      end if;
    end if;

    if v_p ? 'weight_options' then
      if jsonb_typeof(v_p -> 'weight_options') is distinct from 'array'
         or jsonb_array_length(v_p -> 'weight_options') = 0 then
        raise exception 'a weighed item needs at least one amount it is sold in'
          using errcode = '22023';
      end if;
      for v_amount in select * from jsonb_array_elements(v_p -> 'weight_options') loop
        if jsonb_typeof(v_amount -> 'grams') is distinct from 'number'
           or (v_amount ->> 'grams')::numeric <> trunc((v_amount ->> 'grams')::numeric)
           or (v_amount ->> 'grams')::numeric <= 0 then
          raise exception 'an amount must be whole grams above zero' using errcode = '22023';
        end if;
      end loop;
    elsif not exists (select 1 from weight_options where item_id = p_edit.item_id) then
      raise exception 'a weighed item needs at least one amount it is sold in'
        using errcode = '22023';
    end if;

    update items set sold_by_weight = true, price_per_kg = v_kg
     where id = p_edit.item_id;
    if v_p ? 'weight_options' then
      -- replaced as a set, but an amount the shop still sells keeps its id: a
      -- cart names an amount by id, so re-issuing the ids on every save would
      -- empty the carts of everyone holding that amount (reviewer fault A7).
      -- Only the amounts that are gone are deleted, the ones that stay are
      -- re-ordered, and the new ones are added.
      delete from weight_options w
       where w.item_id = p_edit.item_id
         and w.grams not in (
           select (a ->> 'grams')::int
             from jsonb_array_elements(v_p -> 'weight_options') a);
      for v_amount, v_ord in
        select a, ord from jsonb_array_elements(v_p -> 'weight_options')
             with ordinality as e(a, ord)
      loop
        update weight_options
           set sort_order = v_ord::int
         where item_id = p_edit.item_id and grams = (v_amount ->> 'grams')::int;
        if not found then
          insert into weight_options (item_id, grams, sort_order)
          values (p_edit.item_id, (v_amount ->> 'grams')::int, v_ord::int);
        end if;
      end loop;
    end if;
  end if;

  -- the rule is the state the item is in after the edit, whichever keys the
  -- proposal happened to carry: a weighed item never carries choices, because
  -- the resolver prices a weighed line by the kilo and adds nothing for them
  -- (reviewer fault A3, QA's third door). The guards above catch the three
  -- shapes we know; this one catches the item as it now stands, so a path
  -- nobody thought of still ends refused rather than giving an extra away.
  if exists (select 1 from items
              where id = p_edit.item_id and sold_by_weight)
     and exists (select 1 from item_option_groups
                  where item_id = p_edit.item_id) then
    raise exception 'a weighed item cannot carry choices' using errcode = '22023';
  end if;
end $$;
