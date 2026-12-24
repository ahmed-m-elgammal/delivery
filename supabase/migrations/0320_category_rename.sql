-- 0320: a vendor renames a catalog, and an admin approves it.
--
-- Why this file exists. The menu grid (PR 810) shows a shop's menu as columns of
-- catalogs, and a shop could open a column and add items to it but could not
-- change the column's name at all. categories is select-only for a vendor
-- (0022_catalog_visibility), and the only writes to it are the two inserts
-- inside approve_item_edit that create a section as a side effect of approving
-- an item that names it (0032_approve_item_edit, repeated in 0052 and 0170). Ali
-- asked for a rename from the grid on 24 Dec 2026.
--
-- What it is. A queued change, the way every other menu edit works (rules-v1
-- 13.1): the vendor submits a proposal, an admin approves it, and only then does
-- categories.name change. The proposal lives in its own table and not in
-- item_edits: a row there with no item is read by approve_item_edit as a NEW
-- ITEM, so a catalog rename queued in that table would be applied as an item or
-- refused as a malformed one, and the approvals screen would have to guess. Two
-- tables, two shapes, two functions - they cannot be confused.
--
-- Who may. A vendor member queues a rename for a catalog of their own vendor;
-- only an admin approves or rejects it. Approving writes one audit_log row in
-- the vocabulary 0238 already uses for a name change, so the trail answers who
-- renamed which catalog, from what to what, and when (0011, 0209).

create table category_edits (
  id uuid primary key default gen_random_uuid(),
  vendor_id uuid not null references vendors (id) on delete cascade,
  category_id uuid not null references categories (id) on delete cascade,
  -- { name: { ar?: text, en?: text } } - the same localized-name shape items use
  proposed jsonb not null,
  status text not null default 'pending' check (status in ('pending', 'approved', 'rejected')),
  submitted_by uuid references users (id),
  submitted_at timestamptz not null default now(),
  reviewed_by uuid references users (id),
  reviewed_at timestamptz,
  review_note text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

comment on table category_edits is
  'A vendor''s proposed rename of one of its own catalogs (0320). Pending until an admin approves it; approving writes categories.name and one audit_log row. A rename is never queued in item_edits, where a row with no item means a new item.';

create trigger category_edits_updated_at before update on category_edits
  for each row execute function set_updated_at();

-- One pending rename per catalog: a second click queues nothing new, and the
-- door below turns the conflict into a code the screen can word.
create unique index category_edits_one_pending
  on category_edits (category_id) where status = 'pending';
create index category_edits_vendor_pending
  on category_edits (vendor_id, submitted_at) where status = 'pending';

alter table category_edits enable row level security;

-- A vendor reads its own proposals; an admin reads every one, because the
-- approvals queue is the admin's screen.
create policy category_edits_read on category_edits for select
  using (is_vendor_member(vendor_id) or is_admin());

-- A vendor may only queue a pending row it authored, for a catalog of its own
-- vendor, with no reviewer on it. No update or delete policy exists: a queued
-- row cannot be edited or withdrawn from a browser.
create policy category_edits_vendor_insert on category_edits for insert
  with check (
    is_vendor_member(vendor_id)
    and status = 'pending'
    and submitted_by = (select auth.uid())
    and reviewed_by is null
    and reviewed_at is null
    and review_note is null
    and exists (select 1 from categories c
                 where c.id = category_edits.category_id
                   and c.vendor_id = category_edits.vendor_id)
  );

-- The vendor's door: the policy cannot look inside `proposed`, so the shape is
-- checked here before a row is queued, the way 0171 checks a choices proposal.
create or replace function submit_category_rename(p_category_id uuid, p_name jsonb)
returns uuid
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_vendor uuid;
  v_ar text;
  v_en text;
  v_id uuid;
begin
  select vendor_id into v_vendor from categories where id = p_category_id;
  if not found then
    raise exception 'category_rename:not_found' using errcode = 'P0001';
  end if;
  -- P0001 like every other guard in this function, not 42501: the message is a
  -- rule a vendor reads ("not your catalog"), and the door's refusals are one
  -- family. The admin-only functions below keep 42501, because those really are
  -- a permission and the queue's caller is a different one.
  if not is_vendor_member(v_vendor) then
    raise exception 'category_rename:not_allowed' using errcode = 'P0001';
  end if;
  if p_name is null or jsonb_typeof(p_name) is distinct from 'object' then
    raise exception 'category_rename:invalid_name' using errcode = 'P0001';
  end if;
  if (p_name ? 'ar' and jsonb_typeof(p_name -> 'ar') is distinct from 'string')
     or (p_name ? 'en' and jsonb_typeof(p_name -> 'en') is distinct from 'string') then
    raise exception 'category_rename:invalid_name' using errcode = 'P0001';
  end if;
  v_ar := nullif(btrim(p_name ->> 'ar'), '');
  v_en := nullif(btrim(p_name ->> 'en'), '');
  if v_ar is null and v_en is null then
    raise exception 'category_rename:blank_name' using errcode = 'P0001';
  end if;
  if exists (select 1 from category_edits
              where category_id = p_category_id and status = 'pending') then
    raise exception 'category_rename:already_pending' using errcode = 'P0001';
  end if;
  -- A name another of this shop's catalogs already carries is refused here: the
  -- item approval (0032) finds a proposal's catalog by name in either language
  -- and takes the first match, so two catalogs sharing a name make that choice a
  -- coin toss. Compared exactly and per language, the way 0032 compares.
  if exists (select 1 from categories c
              where c.vendor_id = v_vendor
                and c.id <> p_category_id
                and ((v_ar is not null and c.name ->> 'ar' = v_ar)
                  or (v_en is not null and c.name ->> 'en' = v_en))) then
    raise exception 'category_rename:name_taken' using errcode = 'P0001';
  end if;
  insert into category_edits (vendor_id, category_id, proposed, submitted_by)
    values (v_vendor, p_category_id,
            jsonb_build_object('name', jsonb_strip_nulls(jsonb_build_object('ar', v_ar, 'en', v_en))),
            auth.uid())
    returning id into v_id;
  return v_id;
end $$;

-- The admin's decision. Approving is the only place categories.name changes on
-- a vendor's request, and it writes the trail in the same transaction.
create or replace function approve_category_edit(p_edit_id uuid) returns uuid
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_edit category_edits%rowtype;
  v_proposed jsonb;
  v_ar text;
  v_en text;
  v_before jsonb;
  v_after jsonb;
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

create or replace function reject_category_edit(p_edit_id uuid, p_note text default null)
returns void
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_status text;
begin
  if not is_admin() then
    raise exception 'only an admin can reject a catalog rename' using errcode = '42501';
  end if;
  select status into v_status from category_edits where id = p_edit_id for update;
  if not found then
    raise exception 'catalog edit not found' using errcode = 'P0002';
  end if;
  if v_status <> 'pending' then
    raise exception 'catalog edit is already %', v_status using errcode = 'P0001';
  end if;
  update category_edits
     set status = 'rejected', reviewed_by = auth.uid(), reviewed_at = now(),
         review_note = nullif(btrim(p_note), '')
   where id = p_edit_id;
end $$;

revoke execute on function submit_category_rename(uuid, jsonb) from public, anon;
revoke execute on function approve_category_edit(uuid) from public, anon;
revoke execute on function reject_category_edit(uuid, text) from public, anon;
grant execute on function submit_category_rename(uuid, jsonb) to authenticated;
grant execute on function approve_category_edit(uuid) to authenticated;
grant execute on function reject_category_edit(uuid, text) to authenticated;

comment on function submit_category_rename(uuid, jsonb) is
  'Queues a vendor''s rename of one of its own catalogs (0320). Writes a pending category_edits row and nothing live; approve_category_edit applies it.';
comment on function approve_category_edit(uuid) is
  'Applies an approved catalog rename: categories.name, the proposal''s status, and one audit_log row (0320).';
