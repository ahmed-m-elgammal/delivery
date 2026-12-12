-- 0167: the one writer of an item's option groups.
--
-- Options could not exist before this: the tables have been there since 0004
-- and nothing wrote them. The vendor authoring door is 0170 (a pending
-- item_edits row) and the admin approval path is 0168, so the rule that menu
-- and price changes go live only after admin approval (AGENTS.md rule 6,
-- rules-v1 13.1) holds for options exactly as it holds for a price.
--
-- Proposed shape, inside item_edits.proposed:
--   { "option_groups": [ { "name": {ar?,en?}, "kind": "choice"|"extra",
--                          "min_select": int, "max_select": int|null,
--                          "options": [ { "name": {ar?,en?},
--                                         "price": piasters,
--                                         "is_available": bool } ] } ] }
-- An empty array is legal and means "this item has no choices".
--
-- The groups are created for the vendor and attached to this item. Replacing an
-- item's choices unlinks the old groups from the item; the group rows stay,
-- because another item of the same vendor may share them and a past order line
-- may name them.

-- A stored menu photo key, as the gateway writes it
-- (workers/menu-photos/src/config.ts KEY_PATTERN): menus/<vendor>/<uuid>.<ext>.
-- Anything else is not a photo this system stored, and is refused rather than
-- stored in items.image_key.
create or replace function menu_photo_key_ok(p_key text) returns boolean
language sql immutable set search_path = public, pg_temp as $$
  select p_key is null
      or p_key ~ '^menus/[0-9a-f-]{36}/[0-9a-f-]{36}\.(jpg|png|webp)$'
$$;

-- The same check, for a vendor: the key's vendor segment has to be theirs, or a
-- vendor who learns another vendor's key could attach that photo to their menu.
create or replace function menu_photo_key_of_vendor(p_key text, p_vendor_id uuid)
returns boolean
language sql immutable set search_path = public, pg_temp as $$
  select menu_photo_key_ok(p_key)
     and (p_key is null or split_part(p_key, '/', 2)::uuid = p_vendor_id)
$$;

create or replace function apply_item_option_groups(
  p_vendor_id uuid,
  p_item_id uuid,
  p_groups jsonb
) returns void
language plpgsql set search_path = public, pg_temp as $$
declare
  v_group jsonb;
  v_option jsonb;
  v_name jsonb;
  v_kind text;
  v_min int;
  v_max int;
  v_group_id uuid;
  v_pos int := 0;
  v_opt_pos int;
  v_count int;
  v_ar text;
  v_en text;
begin
  if not exists (select 1 from items
                  where id = p_item_id and vendor_id = p_vendor_id and deleted_at is null) then
    raise exception 'live item not found' using errcode = 'P0002';
  end if;
  if jsonb_typeof(p_groups) is distinct from 'array' then
    raise exception 'option_groups must be an array' using errcode = '22023';
  end if;

  -- unlink first: an item's choices are replaced, never appended to
  delete from item_option_groups where item_id = p_item_id;

  for v_group in select * from jsonb_array_elements(p_groups) loop
    if jsonb_typeof(v_group) is distinct from 'object' then
      raise exception 'each option group must be an object' using errcode = '22023';
    end if;
    v_name := v_group -> 'name';
    v_ar := nullif(btrim(v_name ->> 'ar'), '');
    v_en := nullif(btrim(v_name ->> 'en'), '');
    if jsonb_typeof(v_name) is distinct from 'object' or (v_ar is null and v_en is null) then
      raise exception 'an option group needs a name in ar or en' using errcode = '22023';
    end if;
    v_kind := v_group ->> 'kind';
    if v_kind is null or v_kind not in ('choice', 'extra') then
      raise exception 'option group kind must be choice or extra' using errcode = '22023';
    end if;
    if jsonb_typeof(v_group -> 'options') is distinct from 'array'
       or jsonb_array_length(v_group -> 'options') = 0 then
      raise exception 'an option group needs at least one option' using errcode = '22023';
    end if;
    v_count := jsonb_array_length(v_group -> 'options');
    v_min := coalesce((v_group ->> 'min_select')::int, 0);
    v_max := case when v_group -> 'max_select' is null
                    or jsonb_typeof(v_group -> 'max_select') = 'null'
                  then null else (v_group ->> 'max_select')::int end;
    if v_min < 0 or v_min > v_count then
      raise exception 'min_select must be between 0 and the number of options'
        using errcode = '22023';
    end if;
    if v_max is not null and (v_max < greatest(v_min, 1) or v_max > v_count) then
      raise exception 'max_select must be at least min_select and at most the number of options'
        using errcode = '22023';
    end if;
    if v_kind = 'choice' and coalesce(v_max, 1) > 1 then
      raise exception 'a choice group is one answer, so max_select is 1' using errcode = '22023';
    end if;

    v_pos := v_pos + 1;
    insert into option_groups (vendor_id, name, kind, min_select, max_select)
      values (p_vendor_id,
              jsonb_strip_nulls(jsonb_build_object('ar', v_ar, 'en', v_en)),
              v_kind, v_min, v_max)
      returning id into v_group_id;
    insert into item_option_groups (item_id, group_id, sort_order)
      values (p_item_id, v_group_id, v_pos);

    v_opt_pos := 0;
    for v_option in select * from jsonb_array_elements(v_group -> 'options') loop
      v_opt_pos := v_opt_pos + 1;
      if jsonb_typeof(v_option) is distinct from 'object' then
        raise exception 'each option must be an object' using errcode = '22023';
      end if;
      v_ar := nullif(btrim((v_option -> 'name') ->> 'ar'), '');
      v_en := nullif(btrim((v_option -> 'name') ->> 'en'), '');
      if jsonb_typeof(v_option -> 'name') is distinct from 'object'
         or (v_ar is null and v_en is null) then
        raise exception 'an option needs a name in ar or en' using errcode = '22023';
      end if;
      if jsonb_typeof(v_option -> 'price') is distinct from 'number'
         or (v_option ->> 'price')::numeric <> trunc((v_option ->> 'price')::numeric)
         or (v_option ->> 'price')::numeric < 0 then
        raise exception 'an option price is whole piasters, zero or more'
          using errcode = '22023';
      end if;
      insert into options (group_id, name, price, is_available, sort_order)
        values (v_group_id,
                jsonb_strip_nulls(jsonb_build_object('ar', v_ar, 'en', v_en)),
                (v_option ->> 'price')::bigint,
                coalesce((v_option ->> 'is_available')::boolean, true),
                v_opt_pos);
    end loop;
  end loop;
end $$;

revoke all on function menu_photo_key_of_vendor(text, uuid) from public;
revoke all on function apply_item_option_groups(uuid, uuid, jsonb) from public;
do $grants$ begin
  if exists (select 1 from pg_roles where rolname = 'anon') then
    revoke all on function apply_item_option_groups(uuid, uuid, jsonb) from anon;
  end if;
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    revoke all on function apply_item_option_groups(uuid, uuid, jsonb) from authenticated;
  end if;
end $grants$;
