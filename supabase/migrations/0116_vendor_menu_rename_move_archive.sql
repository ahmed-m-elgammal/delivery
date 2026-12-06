-- 0116: a vendor can rename a live menu item, move it to another category, and
-- remove it from the menu. Extends the live-edit path from 0052; no new
-- approval path.
--
-- Menu edits by vendors go live only after admin approval (AGENTS.md rule 6),
-- so all three ride the same item_edits queue as a price change: the vendor
-- inserts a pending row (0031), an admin approves it with approve_item_edit,
-- and only then does the live row change. Stock stays instant (set_item_availability).
--
-- Live-edit proposed shape, now:
--   { is_available?: bool,
--     variants?: [ { id: uuid, price?: piasters, is_available?: bool } ],
--     name?: { ar?: text, en?: text }       -- at least one non-blank
--     category_id?: uuid,                   -- an active category of the same vendor
--     archive?: true }                      -- alone: no other key with it
--
-- Removal is an archive, never a delete. Past orders point at items
-- (order_items.item_id) and keep their own item_name and variant snapshot, so
-- archiving sets items.deleted_at and nothing else. Every customer-facing
-- reader already hides deleted_at rows (items_read policy 0022, place_order
-- 0035, search_dishes 0078, vendor_menu_page 0052), so an archived item leaves
-- the active menu and the customer app while its row, variants and every order
-- line stay where they are. Renaming never touches order_items.item_name:
-- an order keeps showing what was ordered.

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
             or v_p ? 'category_id' or v_p ? 'archive')
     or (v_p ? 'variants' and jsonb_typeof(v_p -> 'variants') is distinct from 'array')
     or (v_p ? 'is_available' and jsonb_typeof(v_p -> 'is_available') is distinct from 'boolean') then
    raise exception 'live edit needs a name, category, variants, is_available or archive'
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
end $$;
