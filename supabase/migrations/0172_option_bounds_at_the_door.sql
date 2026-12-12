-- 0172: the vendor's door refuses the group shapes that can never be satisfied,
-- and refuses a set built on choices that have moved since.
--
-- 0171 checked names, a kind and one option with a price, but not the bounds.
-- So a minimum above the maximum, a minimum of 2 on a one-answer group, or a
-- maximum past the number of options all queued a pending row: the admin found
-- out at approval, and until then any other client, replay or future writer
-- walked straight through. A group like that, once approved, makes
-- option_selection refuse every selection for the item (0164), so the item
-- stops being orderable.
--
-- Two changes, both narrow:
--   * the bounds rules 0168 already holds are checked here as well, so the queue
--     never receives a shape approval would refuse;
--   * p_expected is the set the client built its form from. When it is given and
--     the item's live set no longer matches it, the door refuses instead of
--     queueing a set that would replace someone else's on approval. It is
--     optional and defaults to null, so an existing caller keeps working.
--
-- 0168 keeps its own checks unchanged: an approval cannot land an unsatisfiable
-- group either way.

-- The item's live choices in the shape the vendor sends, so the two can be
-- compared as one jsonb. Same key names as 0168 reads.
create or replace function item_option_groups_json(p_item_id uuid) returns jsonb
language sql stable set search_path = public, pg_temp as $$
  select coalesce(jsonb_agg(jsonb_build_object(
           'name', g.name,
           'kind', g.kind,
           'min_select', g.min_select,
           'max_select', case when g.kind = 'choice' then 1 else g.max_select end,
           'options', (select coalesce(jsonb_agg(jsonb_build_object(
                                  'name', o.name,
                                  'price', o.price,
                                  'is_available', o.is_available)
                                order by o.sort_order, o.created_at, o.id), '[]'::jsonb)
                         from options o where o.group_id = g.id))
         order by iog.sort_order, g.created_at, g.id), '[]'::jsonb)
    from item_option_groups iog
    join option_groups g on g.id = iog.group_id
   where iog.item_id = p_item_id
$$;

-- 0171, with the bounds and the staleness guard. A superset of the old
-- signature, so the old one is dropped and the new one granted in its place.
drop function if exists submit_item_options_edit(uuid, jsonb);

create or replace function submit_item_options_edit(
  p_item_id uuid,
  p_groups jsonb,
  p_expected jsonb default null
) returns uuid
language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_vendor uuid;
  v_id uuid;
  v_group jsonb;
  v_count int;
  v_min int;
  v_max int;
begin
  if auth.uid() is null then
    raise exception 'submit_item_options_edit:not_signed_in' using errcode = 'P0001';
  end if;
  select vendor_id into v_vendor
    from items
   where id = p_item_id and deleted_at is null;
  if not found then
    raise exception 'submit_item_options_edit:item_not_found' using errcode = 'P0001';
  end if;
  if not (is_vendor_member(v_vendor) or is_admin()) then
    raise exception 'submit_item_options_edit:not_allowed' using errcode = '42501';
  end if;
  if jsonb_typeof(p_groups) is distinct from 'array' then
    raise exception 'submit_item_options_edit:invalid_groups' using errcode = 'P0001';
  end if;
  -- the parts of the shape an admin would otherwise discover at approval time:
  -- names, a kind, at least one whole-piaster option per group
  if exists (
    select 1 from jsonb_array_elements(p_groups) g
     where jsonb_typeof(g) is distinct from 'object'
        or jsonb_typeof(g -> 'name') is distinct from 'object'
        or coalesce(btrim(g -> 'name' ->> 'ar'), '') = ''
           and coalesce(btrim(g -> 'name' ->> 'en'), '') = ''
        or (g ->> 'kind') is null or (g ->> 'kind') not in ('choice', 'extra')
        or jsonb_typeof(g -> 'options') is distinct from 'array'
        or jsonb_array_length(g -> 'options') = 0
        or exists (
          select 1 from jsonb_array_elements(g -> 'options') o
           where jsonb_typeof(o) is distinct from 'object'
              or jsonb_typeof(o -> 'price') is distinct from 'number'
              or (o ->> 'price')::numeric < 0
              or (o ->> 'price')::numeric <> trunc((o ->> 'price')::numeric)
              or (coalesce(btrim(o -> 'name' ->> 'ar'), '') = ''
                  and coalesce(btrim(o -> 'name' ->> 'en'), '') = ''))
  ) then
    raise exception 'submit_item_options_edit:invalid_groups' using errcode = 'P0001';
  end if;

  -- the bounds, in the words 0168 uses: a group the resolver could never
  -- satisfy must not reach the queue at all
  for v_group in select * from jsonb_array_elements(p_groups) loop
    v_count := jsonb_array_length(v_group -> 'options');
    v_min := coalesce((v_group ->> 'min_select')::int, 0);
    v_max := case when v_group -> 'max_select' is null
                    or jsonb_typeof(v_group -> 'max_select') = 'null'
                  then null else (v_group ->> 'max_select')::int end;
    if v_min < 0 or v_min > v_count then
      raise exception 'submit_item_options_edit:invalid_bounds' using errcode = 'P0001';
    end if;
    if v_max is not null and (v_max < 1 or v_max > v_count) then
      raise exception 'submit_item_options_edit:invalid_bounds' using errcode = 'P0001';
    end if;
    if v_max is not null and v_max < v_min then
      raise exception 'submit_item_options_edit:invalid_bounds' using errcode = 'P0001';
    end if;
    if (v_group ->> 'kind') = 'choice' and coalesce(v_max, 1) > 1 then
      raise exception 'submit_item_options_edit:invalid_bounds' using errcode = 'P0001';
    end if;
    -- the same hole the writer had: a one-answer group cannot ask for two, and
    -- max null is read as 1 (0164), so min 2 with max null passes every check
    -- above and can never be satisfied
    if (v_group ->> 'kind') = 'choice' and v_min > 1 then
      raise exception 'submit_item_options_edit:invalid_bounds' using errcode = 'P0001';
    end if;
  end loop;

  -- what the vendor's form was built from: if the item has moved since, this
  -- proposal would replace whatever is live now on approval
  if p_expected is not null and item_option_groups_json(p_item_id) is distinct from p_expected then
    raise exception 'submit_item_options_edit:stale' using errcode = 'P0001';
  end if;

  insert into item_edits (vendor_id, item_id, proposed, status, submitted_by)
    values (v_vendor, p_item_id,
            jsonb_build_object('option_groups', p_groups), 'pending', auth.uid())
    returning id into v_id;
  return v_id;
exception
  -- the one-pending-row index: the vendor already has an edit waiting for this
  -- item, and it cannot be withdrawn, so say so instead of a bare 23505
  when unique_violation then
    raise exception 'submit_item_options_edit:already_pending' using errcode = 'P0001';
end $$;

revoke all on function item_option_groups_json(uuid) from public;
revoke all on function submit_item_options_edit(uuid, jsonb, jsonb) from public;
do $grants$ begin
  if exists (select 1 from pg_roles where rolname = 'anon') then
    revoke all on function item_option_groups_json(uuid) from anon;
    revoke all on function submit_item_options_edit(uuid, jsonb, jsonb) from anon;
  end if;
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    revoke all on function item_option_groups_json(uuid) from authenticated;
    grant execute on function submit_item_options_edit(uuid, jsonb, jsonb) to authenticated;
  end if;
end $grants$;

-- 0168's writer, replaced here with the one check it was missing: a 'choice'
-- group's minimum is at most one. 0168 is already applied, so the fix lives in
-- this migration rather than in that file: the function the database runs is
-- what matters, and editing an applied migration would change nothing on a
-- database that has already seen it. Nothing else about the writer changes: every
-- other check in it keeps the 22023 errcode 0168 gave it, so a caller that
-- already handles those still does. The one rule added here raises P0001 because
-- the database suite asserts refusals through a helper that catches P0001, and a
-- rule nobody can assert is a rule that will rot.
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
    -- a one-answer group that asks for two can never be answered: the resolver
    -- reads its maximum as 1 (0164), so min 2 with max null is unsatisfiable and
    -- the item refuses every selection. 0172 found this missing here too.
    -- P0001, not the 22023 the rest of this function uses: the database suite
    -- asserts refusals through a helper that catches P0001 only, and this is a
    -- rule the suite has to be able to assert. It also matches the door's
    -- invalid_bounds, so a caller sees one errcode for one kind of refusal.
    if v_kind = 'choice' and v_min > 1 then
      raise exception 'a choice group is one answer, so min_select is at most 1' using errcode = 'P0001';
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

revoke all on function apply_item_option_groups(uuid, uuid, jsonb) from public;
do $grants$ begin
  if exists (select 1 from pg_roles where rolname = 'anon') then
    revoke all on function apply_item_option_groups(uuid, uuid, jsonb) from anon;
  end if;
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    revoke all on function apply_item_option_groups(uuid, uuid, jsonb) from authenticated;
  end if;
end $grants$;
