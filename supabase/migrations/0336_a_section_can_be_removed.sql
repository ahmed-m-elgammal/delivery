-- 0336: a section a shop created by mistake can be removed.
--
-- What was missing. A vendor can add a section to the board and there is no way
-- to take one away - not on the board, not inside the section, not in the admin
-- console - so a section added by mistake stays for ever. Found when a test left
-- an empty زيوت section in a live shop on 25 Dec 2026.
--
-- How it is removed. Through the queue the rest of the menu already uses (rules-v1
-- 13.1): the vendor files a request, an admin approves it, and only then does the
-- row go. Nothing here deletes on the vendor's say-so.
--
-- Where the request lives, and why not item_edits. A row in item_edits with no
-- item is read as a NEW ITEM - by approve_item_edit, and by the board's own
-- pending read, which would draw a waiting item named after the section. 0320
-- put catalog-shaped proposals in category_edits for exactly this reason, and a
-- removal is catalog-shaped: it is about a category and never about an item. So
-- it goes there, with `proposed.remove = true` and the section's name, and
-- reject_category_edit already refuses it without a change.
--
-- What it refuses, and why refusing is the whole design. A section that holds
-- items cannot be removed, at either end:
--
--   * the request is refused at once, with the count, so the vendor learns it
--     before an admin is asked to approve anything;
--   * and the approval checks again, because an item can be moved into the
--     section between the two. An approval whose title says "remove a section"
--     must never take a priced, visible item with it, and an admin cannot see
--     that blast radius in the one click.
--
-- What this cannot do. No statement in either function reads, moves, archives or
-- deletes an item: this feature is incapable of losing a menu. The one thing the
-- database itself does to an item row is the `on delete set null` on
-- items.category_id, and it can only reach a row that is already archived
-- (deleted_at is not null), because a live one in the section stops the removal.
-- An archived row that loses its section is still archived and still hidden;
-- nothing about it becomes visible, orderable or deleted. A vendor who wants the
-- section gone moves its items out or removes them, then asks again.
--
-- The count and the delete are one step, not two. The approval takes the section
-- row FOR UPDATE before it counts, and an item insert or a move into the section
-- takes FOR KEY SHARE on that row, so a live item cannot land in the window
-- between the count and the delete: the writer either waits and is seen by the
-- count, or fails on the key that has just gone.
--
-- A section that is not this vendor's is refused (42501), and a request that is
-- already waiting for the same section is refused rather than queued twice.
--
-- The proposal outlives the section. category_edits.category_id was `not null`
-- with `on delete cascade`, so approving a removal would have deleted the very
-- row that recorded the approval. The column is nullable now and the key is set
-- to null instead, and the section's id also travels inside `proposed` so the
-- trail still says which section it was.

alter table category_edits alter column category_id drop not null;
alter table category_edits drop constraint category_edits_category_id_fkey;
alter table category_edits add constraint category_edits_category_id_fkey
  foreign key (category_id) references categories (id) on delete set null;

comment on table category_edits is
  'A vendor''s proposed change to one of its own catalogs: a rename (0320) or a removal (0336), pending until an admin approves it. Never queued in item_edits, where a row with no item means a new item. category_id is null on a removal that has been approved, because the catalog it named is gone; the id stays in proposed.';

-- 1. the vendor's door -------------------------------------------------------

create or replace function request_section_removal(p_category_id uuid) returns uuid
language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_cat categories%rowtype;
  v_items int;
  v_edit uuid;
begin
  select * into v_cat from categories where id = p_category_id;
  if v_cat.id is null then
    raise exception 'section_removal:not_found' using errcode = 'P0002';
  end if;
  -- the vendor's own section, or an admin acting for one
  if not (is_vendor_member(v_cat.vendor_id) or is_admin()) then
    raise exception 'section_removal:not_allowed' using errcode = '42501';
  end if;

  select count(*) into v_items from items
    where category_id = p_category_id and deleted_at is null;
  if v_items > 0 then
    raise exception 'section_removal:has_items:%', v_items using errcode = 'P0001';
  end if;

  -- one pending proposal per section, whether it is a rename or a removal
  if exists (select 1 from category_edits e
              where e.category_id = p_category_id and e.status = 'pending') then
    raise exception 'section_removal:already_pending' using errcode = 'P0001';
  end if;

  insert into category_edits (vendor_id, category_id, proposed, submitted_by)
  values (v_cat.vendor_id, p_category_id,
          jsonb_build_object(
            'remove', true,
            -- the section's id and name as they were when the vendor asked: the
            -- name is what the queue reads, the id survives the row's own key
            'category_id', p_category_id,
            'name', v_cat.name),
          auth.uid())
  returning id into v_edit;

  return v_edit;
end $$;

revoke all on function request_section_removal(uuid) from public, anon;
grant execute on function request_section_removal(uuid) to authenticated, service_role;

comment on function request_section_removal(uuid) is
  'Queues a vendor''s removal of one of its own empty catalogs (0336). Refuses a section with items, another vendor''s section, and a second pending request. Writes a pending category_edits row and nothing live.';

-- 2. the admin's decision ----------------------------------------------------
--
-- 0320's approve_category_edit with one branch in front of the rename: a
-- proposal that says remove. Everything the rename does after that is unchanged.

create or replace function approve_category_edit(p_edit_id uuid) returns uuid
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_edit category_edits%rowtype;
  v_proposed jsonb;
  v_ar text;
  v_en text;
  v_before jsonb;
  v_after jsonb;
  -- a removal: the section the request names, and how many items it holds at
  -- the moment an admin approves it
  v_remove uuid;
  v_items int;
  v_section categories%rowtype;
begin
  if not is_admin() then
    raise exception 'only an admin can approve a catalog rename' using errcode = '42501';
  end if;
  select * into v_edit from category_edits where id = p_edit_id for update;
  if not found then
    raise exception 'catalog edit not found' using errcode = 'P0002';
  end if;
  if v_edit.status <> 'pending' then
    raise exception 'catalog edit is already %', v_edit.status using errcode = 'P0001';
  end if;

  -- A section removal. Nothing about an item is touched here: this branch is
  -- incapable of it, which is the point. The section must still be this
  -- vendor's and still be empty now, not only when the request was filed - an
  -- item can be moved into it in between, and an approval whose title says
  -- "remove a section" must never take items with it.
  if v_edit.proposed -> 'remove' = 'true'::jsonb then
    -- The id comes out of a jsonb a vendor can write through PostgREST, so it is
    -- checked as a uuid before it is cast: a hand-made row with any other shape
    -- would otherwise reach an admin as 22P02 instead of a refusal. A row with
    -- no usable id falls back to the key the queue wrote.
    if coalesce(v_edit.proposed ->> 'category_id', '')
         ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
      v_remove := (v_edit.proposed ->> 'category_id')::uuid;
    else
      v_remove := v_edit.category_id;
    end if;
    if v_remove is null then
      raise exception 'section_removal:not_found' using errcode = 'P0002';
    end if;
    -- FOR UPDATE, and not only the count: a concurrent insert or move into the
    -- section takes FOR KEY SHARE on this row, which conflicts with this lock,
    -- so it either waits and is then seen by the count below or fails on the
    -- vanished key. Without it the count and the delete are two statements with
    -- a window between them, and an item committed into that window would land
    -- uncategorized instead of refusing the approval.
    select * into v_section from categories
      where id = v_remove and vendor_id = v_edit.vendor_id
      for update;
    if v_section.id is null then
      raise exception 'section_removal:not_found' using errcode = 'P0002';
    end if;
    select count(*) into v_items from items
      where category_id = v_remove and deleted_at is null;
    if v_items > 0 then
      raise exception 'section_removal:has_items:%', v_items using errcode = 'P0001';
    end if;
    delete from categories where id = v_remove;
    update category_edits
       set status = 'approved', reviewed_by = auth.uid(), reviewed_at = now()
     where id = p_edit_id;
    insert into audit_log (actor_id, action, table_name, row_id, diff)
    values (auth.uid(), 'admin_remove_category', 'categories', v_remove::text,
            jsonb_build_object(
              'vendor_id', v_edit.vendor_id,
              'name_ar', v_section.name ->> 'ar',
              'name_en', v_section.name ->> 'en'));
    return null;
  end if;

  v_proposed := v_edit.proposed -> 'name';
  if jsonb_typeof(v_proposed) is distinct from 'object' then
    raise exception 'proposed catalog name must be an object' using errcode = '22023';
  end if;
  v_ar := nullif(btrim(v_proposed ->> 'ar'), '');
  v_en := nullif(btrim(v_proposed ->> 'en'), '');
  if v_ar is null and v_en is null then
    raise exception 'proposed catalog name cannot be blank' using errcode = '22023';
  end if;
  v_after := jsonb_strip_nulls(jsonb_build_object('ar', v_ar, 'en', v_en));

  select name into v_before from categories where id = v_edit.category_id for update;
  if not found then
    raise exception 'catalog not found' using errcode = 'P0002';
  end if;

  -- The door's name check, run again: another catalog can have taken the name
  -- while this proposal waited for a decision.
  if exists (select 1 from categories c
              where c.vendor_id = v_edit.vendor_id
                and c.id <> v_edit.category_id
                and ((v_after ? 'ar' and c.name ->> 'ar' = v_after ->> 'ar')
                  or (v_after ? 'en' and c.name ->> 'en' = v_after ->> 'en'))) then
    raise exception 'category_rename:name_taken' using errcode = 'P0001';
  end if;

  -- A pending new-item proposal names its catalog by name, and approve_item_edit
  -- resolves that name when the item is approved. Where this rename takes away a
  -- name one of them is queued against, approving it first would send that item
  -- into a fresh catalog created under the old name. Refused rather than
  -- re-pointed: the proposals keep the words the vendor wrote, the admin approves
  -- the items, and this proposal is still pending and can be approved after.
  if exists (select 1 from item_edits e
              where e.vendor_id = v_edit.vendor_id
                and e.status = 'pending'
                and e.item_id is null
                and ((coalesce(v_before ->> 'ar', '') <> ''
                      and coalesce(v_before ->> 'ar', '') <> coalesce(v_after ->> 'ar', '')
                      and coalesce(e.proposed -> 'category' ->> 'ar', '') = v_before ->> 'ar')
                  or (coalesce(v_before ->> 'en', '') <> ''
                      and coalesce(v_before ->> 'en', '') <> coalesce(v_after ->> 'en', '')
                      and coalesce(e.proposed -> 'category' ->> 'en', '') = v_before ->> 'en'))) then
    raise exception 'category_rename:items_pending' using errcode = 'P0001';
  end if;

  update categories set name = v_after where id = v_edit.category_id;
  update category_edits
     set status = 'approved', reviewed_by = auth.uid(), reviewed_at = now()
   where id = p_edit_id;

  insert into audit_log (actor_id, action, table_name, row_id, diff)
  values (auth.uid(), 'admin_rename_category', 'categories', v_edit.category_id::text,
          jsonb_build_object(
            'vendor_id', v_edit.vendor_id,
            'old_name_ar', v_before ->> 'ar',
            'old_name_en', v_before ->> 'en',
            'name_ar', v_after ->> 'ar',
            'name_en', v_after ->> 'en'));
  return v_edit.category_id;
end $$;

revoke execute on function approve_category_edit(uuid) from public;
do $grant$
begin
  if exists (select 1 from pg_roles where rolname = 'anon') then
    revoke execute on function approve_category_edit(uuid) from anon;
  end if;
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    grant execute on function approve_category_edit(uuid) to authenticated;
  end if;
end $grant$;

comment on function approve_category_edit(uuid) is
  'Applies an approved catalog change: a rename writes categories.name, a removal (0336) deletes the empty catalog and nothing else, and either way one audit_log row.';
