-- 0051: the vendor dashboard writes its own branch row.
--
-- What a vendor may change on vendor_branches: the branch name and address in
-- both languages, the phone numbers and the preparation time. Nothing else on
-- the row. is_active (hidden from customers) and location stay with Marketak,
-- and vendor_id and the id can never move.
--
-- Why a function and not an update policy: a policy limits which rows a
-- caller may touch, not which columns, so a vendor could rewrite is_active or
-- vendor_id on its own row. vendor_branches has only a read policy (0017), so
-- a direct update changes nothing for a client. One security definer function
-- owns the write, derives the vendor from the branch, checks the caller against
-- that vendor with is_vendor_member and checks every value before it writes.
--
-- Why two new columns and no type change: schema-v1 section 2 stores name and
-- address as jsonb in both languages (Ali 54280626), but the live columns are
-- still text and four things read them as text: the customer app reads
-- vendor_branches.address as a string, and six SQL tests insert a plain text
-- name. Converting the type would break every open branch on the shared test
-- database the moment this migration runs (docs/decisions-log.md, process rule
-- of 4 Dec). So the bilingual values go in name_i18n and address_i18n, and the
-- function keeps the text columns in step so the readers that exist today keep
-- showing the vendor's current words. The customer app is Arabic-first, so
-- name and address both take the Arabic text and fall back to the English one
-- when Arabic is empty. A later migration can drop the text columns once the
-- customer app reads the jsonb.
--
-- The two copies cannot drift: a trigger watches every update. When the text
-- column changes and the jsonb does not (an admin edit, a script, a future
-- feature), the jsonb is set to null, and the dashboard falls back to the text.
-- When the jsonb changes and the text does not, the text is recomputed from it.
--
-- The preparation time limits are settings (AGENTS.md rule 5), read on every
-- call: branch_prep_time_min and branch_prep_time_max, 5 and 120.
--
-- Errors are P0001 with the message 'update_branch:<code>' so the dashboard maps
-- the code to a localized line, never to server text:
--   not_signed_in, branch_not_found, not_your_branch, invalid_name,
--   invalid_address, invalid_phones, invalid_prep_time

alter table vendor_branches add column if not exists name_i18n jsonb;
alter table vendor_branches add column if not exists address_i18n jsonb;

insert into settings (key, value, description) values
  ('branch_prep_time_min', '5'::jsonb, 'Shortest preparation time a branch can set, in minutes'),
  ('branch_prep_time_max', '120'::jsonb, 'Longest preparation time a branch can set, in minutes')
on conflict (key) do nothing;

create or replace function update_vendor_branch(
  p_branch_id uuid,
  p_name jsonb,
  p_address jsonb,
  p_phones text[],
  p_prep_time_min int
) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_vendor uuid;
  v_name_ar text;
  v_name_en text;
  v_addr_ar text;
  v_addr_en text;
  v_phones text[];
  v_min int;
  v_max int;
  v_row vendor_branches%rowtype;
begin
  if (select auth.uid()) is null then
    raise exception 'update_branch:not_signed_in' using errcode = 'P0001';
  end if;

  -- lock the row so two saves of the same branch run one after the other
  select vendor_id into v_vendor from vendor_branches where id = p_branch_id for update;
  if not found then
    raise exception 'update_branch:branch_not_found' using errcode = 'P0001';
  end if;
  if not is_vendor_member(v_vendor) then
    raise exception 'update_branch:not_your_branch' using errcode = 'P0001';
  end if;

  -- name: an object with string ar and en; at least one language is filled
  if jsonb_typeof(p_name) is distinct from 'object'
     or jsonb_typeof(p_name -> 'ar') is distinct from 'string'
     or jsonb_typeof(p_name -> 'en') is distinct from 'string' then
    raise exception 'update_branch:invalid_name' using errcode = 'P0001';
  end if;
  v_name_ar := btrim(p_name ->> 'ar');
  v_name_en := btrim(p_name ->> 'en');
  if (v_name_ar = '' and v_name_en = '')
     or char_length(v_name_ar) > 120 or char_length(v_name_en) > 120 then
    raise exception 'update_branch:invalid_name' using errcode = 'P0001';
  end if;

  -- address: same shape, either language may be empty, both may be
  if jsonb_typeof(p_address) is distinct from 'object'
     or jsonb_typeof(p_address -> 'ar') is distinct from 'string'
     or jsonb_typeof(p_address -> 'en') is distinct from 'string' then
    raise exception 'update_branch:invalid_address' using errcode = 'P0001';
  end if;
  v_addr_ar := btrim(p_address ->> 'ar');
  v_addr_en := btrim(p_address ->> 'en');
  if char_length(v_addr_ar) > 300 or char_length(v_addr_en) > 300 then
    raise exception 'update_branch:invalid_address' using errcode = 'P0001';
  end if;

  -- phones: Western digits with an optional leading plus, 7 to 15 digits, at
  -- most five, no number twice. Spaces and dashes are stripped before the check
  -- so the stored number is the one WhatsApp and tel: links can use as typed.
  if p_phones is null then
    raise exception 'update_branch:invalid_phones' using errcode = 'P0001';
  end if;
  select coalesce(array_agg(regexp_replace(p, '[ -]', '', 'g') order by ord), '{}')
    into v_phones from unnest(p_phones) with ordinality as t(p, ord);
  if cardinality(v_phones) > 5
     or exists (select 1 from unnest(v_phones) p where p !~ '^\+?[0-9]{7,15}$')
     or (select count(distinct p) from unnest(v_phones) p) <> cardinality(v_phones) then
    raise exception 'update_branch:invalid_phones' using errcode = 'P0001';
  end if;

  -- prep time: whole minutes inside the settings range
  select coalesce((value #>> '{}')::int, 5) into v_min from settings where key = 'branch_prep_time_min';
  select coalesce((value #>> '{}')::int, 120) into v_max from settings where key = 'branch_prep_time_max';
  v_min := coalesce(v_min, 5);
  v_max := coalesce(v_max, 120);
  if p_prep_time_min is null or p_prep_time_min < v_min or p_prep_time_min > v_max then
    raise exception 'update_branch:invalid_prep_time' using errcode = 'P0001';
  end if;

  update vendor_branches
     set name_i18n = jsonb_build_object('ar', v_name_ar, 'en', v_name_en),
         address_i18n = jsonb_build_object('ar', v_addr_ar, 'en', v_addr_en),
         name = coalesce(nullif(v_name_ar, ''), v_name_en),
         address = coalesce(nullif(v_addr_ar, ''), nullif(v_addr_en, '')),
         phones = v_phones,
         prep_time_min = p_prep_time_min
   where id = p_branch_id
   returning * into v_row;

  return jsonb_build_object(
    'id', v_row.id,
    'name', v_row.name_i18n,
    'address', v_row.address_i18n,
    'phones', to_jsonb(v_row.phones),
    'prep_time_min', v_row.prep_time_min);
end $$;

revoke execute on function update_vendor_branch(uuid, jsonb, jsonb, text[], int) from public;
grant execute on function update_vendor_branch(uuid, jsonb, jsonb, text[], int) to authenticated;

-- Keeps name/name_i18n and address/address_i18n describing the same words.
-- update_vendor_branch changes both together, so it passes through untouched.
create or replace function vendor_branches_sync_i18n() returns trigger
language plpgsql as $$
begin
  if new.name is distinct from old.name and new.name_i18n is not distinct from old.name_i18n then
    new.name_i18n := null;
  elsif new.name_i18n is distinct from old.name_i18n and new.name_i18n is not null then
    new.name := coalesce(nullif(new.name_i18n ->> 'ar', ''), nullif(new.name_i18n ->> 'en', ''));
  end if;

  if new.address is distinct from old.address and new.address_i18n is not distinct from old.address_i18n then
    new.address_i18n := null;
  elsif new.address_i18n is distinct from old.address_i18n and new.address_i18n is not null then
    new.address := coalesce(nullif(new.address_i18n ->> 'ar', ''), nullif(new.address_i18n ->> 'en', ''));
  end if;
  return new;
end $$;

drop trigger if exists vendor_branches_sync_i18n on vendor_branches;
create trigger vendor_branches_sync_i18n before update of name, address, name_i18n, address_i18n
  on vendor_branches for each row execute function vendor_branches_sync_i18n();
