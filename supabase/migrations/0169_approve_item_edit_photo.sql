-- 0169: an approved new item keeps its photo and its choices.
--
-- The import flow already sends photo_ref in item_edits.proposed (0032
-- documents the key, web/src/features/menu-import writes it), and this function
-- inserted the item without it, so every imported photo was thrown away at the
-- moment of approval. The insert now stores it in items.image_key, checked
-- against the gateway's own key shape (0167 menu_photo_key_ok).
--
-- A proposal may also carry option_groups (0167); they are attached to the new
-- item before the edit is marked approved, so the item goes live complete.
-- Nothing else about approval changes.

create or replace function approve_item_edit(p_edit_id uuid) returns uuid
language plpgsql security definer set search_path = public as $$
declare
  v_edit item_edits%rowtype;
  v_p jsonb;
  v_cat jsonb;
  v_cat_id uuid;
  v_item_id uuid;
  v_variant jsonb;
  v_pos int := 0;
begin
  if not is_admin() then
    raise exception 'only an admin can approve a menu edit' using errcode = '42501';
  end if;

  select * into v_edit from item_edits where id = p_edit_id for update;
  if not found then
    raise exception 'menu edit not found' using errcode = 'P0002';
  end if;
  if v_edit.status <> 'pending' then
    raise exception 'menu edit is already %', v_edit.status using errcode = 'P0001';
  end if;
  if v_edit.item_id is not null then
    perform apply_live_item_edit(v_edit);
    update item_edits
       set status = 'approved', reviewed_by = auth.uid(), reviewed_at = now()
     where id = p_edit_id;
    return v_edit.item_id;
  end if;

  v_p := v_edit.proposed;
  if jsonb_typeof(v_p) is distinct from 'object'
     or jsonb_typeof(v_p -> 'name') is distinct from 'object'
     or (coalesce(v_p -> 'name' ->> 'ar', '') = '' and coalesce(v_p -> 'name' ->> 'en', '') = '') then
    raise exception 'proposed item needs a name' using errcode = '22023';
  end if;
  if jsonb_typeof(v_p -> 'variants') is distinct from 'array' or jsonb_array_length(v_p -> 'variants') = 0 then
    raise exception 'proposed item needs at least one variant' using errcode = '22023';
  end if;
  for v_variant in select * from jsonb_array_elements(v_p -> 'variants') loop
    if jsonb_typeof(v_variant -> 'price') is distinct from 'number'
       or (v_variant ->> 'price')::numeric <> trunc((v_variant ->> 'price')::numeric)
       or (v_variant ->> 'price')::numeric < 0 then
      raise exception 'variant price must be whole piasters, zero or more' using errcode = '22023';
    end if;
  end loop;

  -- reuse the vendor's category with the same name in either language, else create it
  v_cat := coalesce(v_p -> 'category', '{}'::jsonb);
  if jsonb_typeof(v_cat) = 'object' and (coalesce(v_cat ->> 'ar', '') <> '' or coalesce(v_cat ->> 'en', '') <> '') then
    select c.id into v_cat_id from categories c
     where c.vendor_id = v_edit.vendor_id
       and ((coalesce(v_cat ->> 'ar', '') <> '' and c.name ->> 'ar' = v_cat ->> 'ar')
         or (coalesce(v_cat ->> 'en', '') <> '' and c.name ->> 'en' = v_cat ->> 'en'))
     order by c.sort_order, c.created_at
     limit 1;
    if v_cat_id is null then
      insert into categories (vendor_id, name, sort_order)
        values (v_edit.vendor_id, v_cat,
                coalesce((select max(sort_order) from categories where vendor_id = v_edit.vendor_id), 0) + 1)
        returning id into v_cat_id;
    end if;
  end if;

  -- the photo the vendor sent with the item, if any: a stored menu photo key
  -- and nothing else (0167). Without this the key the import wrote in
  -- proposed.photo_ref was dropped here and the item had no picture for ever.
  if v_p ? 'photo_ref' then
    if jsonb_typeof(v_p -> 'photo_ref') not in ('string', 'null')
       or not menu_photo_key_of_vendor(v_p ->> 'photo_ref', v_edit.vendor_id) then
      raise exception 'photo_ref must be a stored menu photo key' using errcode = '22023';
    end if;
  end if;

  insert into items (vendor_id, category_id, name, is_available, sort_order, image_key)
    values (v_edit.vendor_id, v_cat_id, v_p -> 'name',
            coalesce((v_p ->> 'is_available')::boolean, true),
            coalesce((select max(sort_order) from items where vendor_id = v_edit.vendor_id), 0) + 1,
            case when jsonb_typeof(v_p -> 'photo_ref') = 'string'
                 then v_p ->> 'photo_ref' end)
    returning id into v_item_id;

  for v_variant in select * from jsonb_array_elements(v_p -> 'variants') loop
    v_pos := v_pos + 1;
    insert into item_variants (item_id, label, price, is_available, sort_order)
      values (v_item_id,
              case when jsonb_typeof(v_variant -> 'label') = 'object' then v_variant -> 'label' else '{}'::jsonb end,
              (v_variant ->> 'price')::bigint,
              coalesce((v_variant ->> 'is_available')::boolean, true),
              v_pos);
  end loop;

  -- choices the proposal carried, attached now that the item has an id (0167)
  if v_p ? 'option_groups' then
    perform apply_item_option_groups(v_edit.vendor_id, v_item_id, v_p -> 'option_groups');
  end if;

  update item_edits
     set status = 'approved', reviewed_by = auth.uid(), reviewed_at = now()
   where id = p_edit_id;
  return v_item_id;
end $$;

revoke execute on function approve_item_edit(uuid) from public;
do $grants$ begin
  if exists (select 1 from pg_roles where rolname = 'anon') then
    revoke execute on function approve_item_edit(uuid) from anon;
  end if;
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    grant execute on function approve_item_edit(uuid) to authenticated;
  end if;
end $grants$;
