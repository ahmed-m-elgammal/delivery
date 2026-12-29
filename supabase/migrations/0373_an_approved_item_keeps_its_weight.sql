-- 0373: an approved item keeps its weight, or is refused and says why.
--
-- The vendor half of the by-weight defect. A supermarket marks an item sold by
-- the kilo, sets a price per kilo and the amounts it sells (125 g, 500 g, 1 kg),
-- and the proposal reaches the approval queue. 0170's approve wrote name,
-- availability, photo and variants, and dropped sold_by_weight, price_per_kg and
-- the amounts: the vendor believed it worked, the customer saw a plain item
-- priced at zero, and nobody was told. That is worse than no feature.
--
-- So the proposal may now carry three keys, and approval applies them:
--   sold_by_weight: bool
--   price_per_kg:   whole piasters, required when the flag is true
--   weight_options: [ { grams: whole int > 0 } ], at least one when the flag is
--                   true, written in the order the vendor sent them
--
-- An item that could not be sold is refused here rather than going live:
-- a weighed item with no kilo price or no amounts raises 22023, the edit stays
-- pending, and the vendor can fix it. A plain item that carries a kilo price or
-- amounts is refused too - that is a client bug, not a silent no-op.
--
-- The variant row is written exactly as before: it is what a line points at,
-- and it is why a weighed item made here can be sold at all (0369).

create or replace function approve_item_edit(p_edit_id uuid) returns uuid
language plpgsql security definer set search_path = public as $$
declare
  v_edit item_edits%rowtype;
  v_p jsonb;
  v_cat jsonb;
  v_cat_id uuid;
  v_item_id uuid;
  v_variant jsonb;
  v_amount jsonb;
  v_pos int := 0;
  v_weighed boolean;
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

  -- the weight the vendor sent, checked before anything is written
  -- the type is checked before the cast: `1` is a bad proposal (22023), not a
  -- raw 22P02 the dashboard cannot explain (reviewer fault A6)
  if v_p ? 'sold_by_weight'
     and jsonb_typeof(v_p -> 'sold_by_weight') is distinct from 'boolean' then
    raise exception 'sold_by_weight must be true or false' using errcode = '22023';
  end if;
  v_weighed := coalesce((v_p ->> 'sold_by_weight')::boolean, false);
  if v_weighed then
    if jsonb_typeof(v_p -> 'price_per_kg') is distinct from 'number'
       or (v_p ->> 'price_per_kg')::numeric <> trunc((v_p ->> 'price_per_kg')::numeric)
       or (v_p ->> 'price_per_kg')::numeric <= 0 then
      raise exception 'a weighed item needs a whole price per kilo above zero'
        using errcode = '22023';
    end if;
    if jsonb_typeof(v_p -> 'weight_options') is distinct from 'array'
       or jsonb_array_length(v_p -> 'weight_options') = 0 then
      raise exception 'a weighed item needs at least one amount it is sold in'
        using errcode = '22023';
    end if;
    -- a weighed item cannot carry priced choices: a weighed line is priced by
    -- the kilo and the resolver adds nothing for choices, so a paid extra would
    -- be given away (reviewer fault A3)
    if v_p ? 'option_groups'
       and jsonb_typeof(v_p -> 'option_groups') = 'array'
       and jsonb_array_length(v_p -> 'option_groups') > 0 then
      raise exception 'a weighed item cannot carry choices' using errcode = '22023';
    end if;
    for v_amount in select * from jsonb_array_elements(v_p -> 'weight_options') loop
      if jsonb_typeof(v_amount -> 'grams') is distinct from 'number'
         or (v_amount ->> 'grams')::numeric <> trunc((v_amount ->> 'grams')::numeric)
         or (v_amount ->> 'grams')::numeric <= 0 then
        raise exception 'an amount must be whole grams above zero' using errcode = '22023';
      end if;
    end loop;
  elsif (v_p ? 'price_per_kg' and jsonb_typeof(v_p -> 'price_per_kg') <> 'null')
        or (v_p ? 'weight_options'
            and jsonb_typeof(v_p -> 'weight_options') = 'array'
            and jsonb_array_length(v_p -> 'weight_options') > 0) then
    raise exception 'a plain item cannot carry a kilo price or amounts'
      using errcode = '22023';
  end if;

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

  insert into items (vendor_id, category_id, name, is_available, sort_order, image_key,
                     sold_by_weight, price_per_kg)
    values (v_edit.vendor_id, v_cat_id, v_p -> 'name',
            coalesce((v_p ->> 'is_available')::boolean, true),
            coalesce((select max(sort_order) from items where vendor_id = v_edit.vendor_id), 0) + 1,
            case when jsonb_typeof(v_p -> 'photo_ref') = 'string'
                 then v_p ->> 'photo_ref' end,
            v_weighed,
            case when v_weighed then (v_p ->> 'price_per_kg')::bigint end)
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

  -- the amounts the item is sold in, in the vendor's order
  if v_weighed then
    insert into weight_options (item_id, grams, sort_order)
    select v_item_id, (a ->> 'grams')::int,
           row_number() over (order by ord)
      from jsonb_array_elements(v_p -> 'weight_options')
           with ordinality as e(a, ord);
  end if;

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
