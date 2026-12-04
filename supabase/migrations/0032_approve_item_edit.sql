-- 0032: the server function that applies an approved menu proposal
-- (schema-v1 section 3, rules-v1 13.1). A vendor queues a pending item_edits
-- row (0031); only an admin can approve it, and approving writes the live
-- category, item and variants in one transaction. Rejecting only closes the row.
--
-- The proposed jsonb shape (written by the web import, see
-- web/src/features/menu-import/domain/proposals.ts):
--   { name: {ar?,en?}, category: {ar?,en?}, is_available: bool, photo_ref: text|null,
--     variants: [ { label: {ar?,en?} | null, price: integer piasters, is_available: bool } ] }
-- A null variant label is the default variant of a plain item; it is stored as
-- an empty object because item_variants.label is not null.
--
-- Only NEW items (item_id null) are applied here. Editing a live item would
-- have to replace its variants while order lines may point at them, so that
-- case raises feature_not_supported until its own migration decides how.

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
    raise exception 'editing a live item is not supported yet' using errcode = '0A000';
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

create or replace function reject_item_edit(p_edit_id uuid, p_note text default null) returns void
language plpgsql security definer set search_path = public as $$
declare
  v_status text;
begin
  if not is_admin() then
    raise exception 'only an admin can reject a menu edit' using errcode = '42501';
  end if;
  select status into v_status from item_edits where id = p_edit_id for update;
  if not found then
    raise exception 'menu edit not found' using errcode = 'P0002';
  end if;
  if v_status <> 'pending' then
    raise exception 'menu edit is already %', v_status using errcode = 'P0001';
  end if;
  update item_edits
     set status = 'rejected', reviewed_by = auth.uid(), reviewed_at = now(),
         review_note = nullif(btrim(p_note), '')
   where id = p_edit_id;
end $$;

-- callable by a signed-in user (the function itself checks the admin role);
-- never by anonymous callers
revoke execute on function approve_item_edit(uuid) from public;
revoke execute on function reject_item_edit(uuid, text) from public;
do $grants$ begin
  if exists (select 1 from pg_roles where rolname = 'anon') then
    revoke execute on function approve_item_edit(uuid) from anon;
    revoke execute on function reject_item_edit(uuid, text) from anon;
  end if;
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    grant execute on function approve_item_edit(uuid) to authenticated;
    grant execute on function reject_item_edit(uuid, text) to authenticated;
  end if;
end $grants$;
