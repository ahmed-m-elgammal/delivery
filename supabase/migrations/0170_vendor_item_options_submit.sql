-- 0170: the vendor's door for item choices.
--
-- Options are menu content with prices in them, so they go live the way every
-- other menu change does: the vendor queues a pending item_edits row (0031) and
-- an admin approves it (0052 approve_item_edit, which reaches 0168's live edit
-- or 0169's new item). This function is the vendor's half: it checks the shape
-- before writing the row, so a malformed proposal never reaches the queue where
-- the admin would only find out at approval time.
--
-- It exists because the insert policy alone cannot check the inside of
-- `proposed`, and because the dashboard's item sheet sends name, price and
-- preparation in one row: an options editor can call this with the same item and
-- the same queue, one pending row per item as the index requires
-- (item_edits_one_pending_per_item).
--
-- Not built here: the dashboard form that calls it. Until that lands, choices
-- are authored through this function only (an admin console call or a script),
-- and the customer app shows whatever the approved rows say.
create or replace function submit_item_options_edit(p_item_id uuid, p_groups jsonb)
returns uuid
language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_vendor uuid;
  v_id uuid;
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
  -- the parts of the shape an admin would otherwise discover at approval time:
  -- names, a kind, and at least one whole-piaster option per group
  if jsonb_typeof(p_groups) is distinct from 'array' then
    raise exception 'submit_item_options_edit:invalid_groups' using errcode = 'P0001';
  end if;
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

revoke all on function submit_item_options_edit(uuid, jsonb) from public;
do $grants$ begin
  if exists (select 1 from pg_roles where rolname = 'anon') then
    revoke all on function submit_item_options_edit(uuid, jsonb) from anon;
  end if;
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    grant execute on function submit_item_options_edit(uuid, jsonb) to authenticated;
  end if;
end $grants$;
