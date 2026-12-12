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
