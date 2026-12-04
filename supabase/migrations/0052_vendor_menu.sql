-- 0052: the vendor menu screens on real data (tasks.md 4.5, rules-v1 13.1).
--   1. vendor_menu_page(): one keyset page of the vendor's own menu, with the
--      variants and whether a price change is already waiting for approval.
--   2. set_item_availability(): the in-stock switch. Running out is not a
--      price or menu change, so it does not go through the approval queue
--      (decision logged, correctable by Ali).
--   3. approve_item_edit() now applies an edit to a LIVE item (0032 refused
--      it). A live edit changes variant prices and availability only; it never
--      adds or removes a variant, because order lines may point at them.
--   4. One pending edit per live item, so a double click queues one row.
--
-- Live-edit proposed shape (item_edits.item_id not null):
--   { is_available?: bool, variants?: [ { id: uuid, price?: piasters, is_available?: bool } ] }

-- One comparison form for search: Arabic letter variants and marks fold, case folds.
create or replace function menu_search_key(p_text text) returns text
language sql immutable set search_path = public as $$
  select lower(regexp_replace(
    translate(regexp_replace(coalesce(p_text, ''), '[\u064B-\u065F\u0670\u0640]', '', 'g'),
              'أإآٱةىؤئ', 'ااااهيوي'),
    '\s+', ' ', 'g'))
$$;

create or replace function vendor_menu_page(
  p_vendor_id uuid,
  p_category_id uuid default null,
  p_query text default null,
  p_after_sort int default null,
  p_after_id uuid default null,
  p_limit int default 8
) returns table (
  id uuid, category_id uuid, name jsonb, is_available boolean, sort_order int,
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
    select i.id, i.category_id, i.name, i.is_available, i.sort_order
      from items i
     where i.vendor_id = p_vendor_id
       and i.deleted_at is null
       and (p_category_id is null or i.category_id = p_category_id)
       and (v_key = ''
            or strpos(menu_search_key(i.name ->> 'ar'), v_key) > 0
            or strpos(menu_search_key(i.name ->> 'en'), v_key) > 0)
  ), counted as (select count(*) as n from filtered)
  select f.id, f.category_id, f.name, f.is_available, f.sort_order,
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

create or replace function set_item_availability(p_item_id uuid, p_available boolean) returns void
language plpgsql security definer set search_path = public as $$
declare
  v_vendor uuid;
begin
  if p_available is null then
    raise exception 'set_item_availability:invalid' using errcode = 'P0001';
  end if;
  select vendor_id into v_vendor from items where id = p_item_id and deleted_at is null for update;
  if not found then
    raise exception 'set_item_availability:not_found' using errcode = 'P0001';
  end if;
  if not (is_vendor_member(v_vendor) or is_admin()) then
    raise exception 'set_item_availability:not_allowed' using errcode = '42501';
  end if;
  update items set is_available = p_available where id = p_item_id;
end $$;

create unique index item_edits_one_pending_per_item
  on item_edits (item_id) where status = 'pending' and item_id is not null;

-- Applies a pending edit to its live item. Called only by approve_item_edit.
create or replace function apply_live_item_edit(p_edit item_edits) returns void
language plpgsql set search_path = public as $$
declare
  v_p jsonb := p_edit.proposed;
  v_variant jsonb;
  v_id uuid;
  v_price bigint;
  v_avail boolean;
begin
  if not exists (select 1 from items where id = p_edit.item_id
                   and vendor_id = p_edit.vendor_id and deleted_at is null) then
    raise exception 'live item not found' using errcode = 'P0002';
  end if;
  if jsonb_typeof(v_p) is distinct from 'object'
     or not (v_p ? 'variants' or v_p ? 'is_available')
     or (v_p ? 'variants' and jsonb_typeof(v_p -> 'variants') is distinct from 'array')
     or (v_p ? 'is_available' and jsonb_typeof(v_p -> 'is_available') is distinct from 'boolean') then
    raise exception 'live edit needs variants or is_available' using errcode = '22023';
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

  insert into items (vendor_id, category_id, name, is_available, sort_order)
    values (v_edit.vendor_id, v_cat_id, v_p -> 'name',
            coalesce((v_p ->> 'is_available')::boolean, true),
            coalesce((select max(sort_order) from items where vendor_id = v_edit.vendor_id), 0) + 1)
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

  update item_edits
     set status = 'approved', reviewed_by = auth.uid(), reviewed_at = now()
   where id = p_edit_id;
  return v_item_id;
end $$;

-- grants: signed-in callers only, never anonymous; the helper is not callable at all
revoke execute on function apply_live_item_edit(item_edits) from public;
revoke execute on function vendor_menu_page(uuid, uuid, text, int, uuid, int) from public;
revoke execute on function set_item_availability(uuid, boolean) from public;
revoke execute on function approve_item_edit(uuid) from public;
do $grants$ begin
  if exists (select 1 from pg_roles where rolname = 'anon') then
    revoke execute on function apply_live_item_edit(item_edits) from anon;
    revoke execute on function vendor_menu_page(uuid, uuid, text, int, uuid, int) from anon;
    revoke execute on function set_item_availability(uuid, boolean) from anon;
    revoke execute on function approve_item_edit(uuid) from anon;
  end if;
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    revoke execute on function apply_live_item_edit(item_edits) from authenticated;
    grant execute on function vendor_menu_page(uuid, uuid, text, int, uuid, int) to authenticated;
    grant execute on function set_item_availability(uuid, boolean) to authenticated;
    grant execute on function approve_item_edit(uuid) to authenticated;
  end if;
end $grants$;
