-- 0193: the vendor sets each item's own picture, by hand, one item at a time.
--
-- What was missing. items.image_key has existed since 0004 and the customer app
-- already reads it (packages/catalog reads image_key and builds the public
-- address with menuPhotoUrl). Nothing in the dashboard ever wrote it. The only
-- picture that could reach an item was the menu reader's: one photo of a
-- printed page, queued as photo_ref for every item read from that page. So an
-- item's "photo" was the page it was printed on, and no control anywhere let a
-- vendor give one item its own picture.
--
-- Ali's model (15 Dec 2026, app chat): a vendor has catalogs, a catalog has
-- items, each item has its own photo, and the vendor sets those photos by hand,
-- one by one. The AI reader exists to turn a photographed menu into item names
-- and prices and nothing else.
--
-- Where the picture lives. The same gateway and the same private bucket the
-- menu photos already use (workers/menu-photos), under
-- menus/<vendor>/<uuid>.<ext>, so menu_photo_key_of_vendor (0168) accepts the
-- key, items.image_key holds it, and the customer app reads it at
-- /menu/<vendor>/<file> with no new build value and no app change.
--
-- Who writes it. The vendor, through the same approval queue as a price
-- (AGENTS.md rule 6, rules-v1 13.1: menu and price edits go live only after
-- admin approval). 0169 already accepts photo_ref in a live item edit and
-- writes items.image_key when an admin approves it, so this migration adds no
-- new write path and no way around the queue. What it adds is what the menu
-- read says: the picture the item has now, and the one a waiting proposal would
-- give it (or that a waiting proposal takes it away).
--
-- Three columns on the page, guarded the way 0152 guards pending_category_id,
-- so a malformed proposal already sitting in the queue can never make the menu
-- read fail:
--   image_key             the picture the item has now, or null
--   pending_photo_key     the picture its waiting edit proposes, or null
--   pending_photo_removed true when its waiting edit clears the picture
--
-- The upload allowance is 0190's shape on its own table and its own setting:
-- the route spends no neurons, but it writes objects into the bucket and can be
-- called in a loop, so one statement counts the account's UTC day before
-- anything is stored. It is separate from branding_uploads because a vendor
-- photographing a whole menu sets far more than ten pictures and must not spend
-- the logo's allowance to do it.

drop function if exists vendor_menu_page(uuid, uuid, text, int, uuid, int);

create or replace function vendor_menu_page(
  p_vendor_id uuid,
  p_category_id uuid default null,
  p_query text default null,
  p_after_sort int default null,
  p_after_id uuid default null,
  p_limit int default 8
) returns table (
  id uuid, category_id uuid, name jsonb, is_available boolean,
  needs_preparation boolean, sort_order int,
  variants jsonb, has_pending_edit boolean, pending_category_id uuid,
  image_key text, pending_photo_key text, pending_photo_removed boolean,
  total bigint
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
    select i.id, i.category_id, i.name, i.is_available, i.needs_preparation,
           i.sort_order, i.image_key
      from items i
     where i.vendor_id = p_vendor_id
       and i.deleted_at is null
       and (p_category_id is null or i.category_id = p_category_id)
       and (v_key = ''
            or strpos(menu_search_key(i.name ->> 'ar'), v_key) > 0
            or strpos(menu_search_key(i.name ->> 'en'), v_key) > 0)
  ), counted as (select count(*) as n from filtered)
  select f.id, f.category_id, f.name, f.is_available, f.needs_preparation,
         f.sort_order,
         (select coalesce(jsonb_agg(jsonb_build_object(
                   'id', v.id, 'label', v.label, 'price', v.price, 'is_available', v.is_available)
                   order by v.sort_order, v.id), '[]'::jsonb)
            from item_variants v where v.item_id = f.id),
         pe.proposed is not null,
         case when pe.proposed ->> 'category_id'
                   ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
              then (pe.proposed ->> 'category_id')::uuid end,
         f.image_key,
         case when pe.proposed ->> 'photo_ref'
                   ~* '^menus/[0-9a-f-]{36}/[0-9a-f-]{36}\.(jpg|png|webp)$'
              then pe.proposed ->> 'photo_ref' end,
         coalesce(pe.proposed ? 'photo_ref'
                  and jsonb_typeof(pe.proposed -> 'photo_ref') = 'null', false),
         (select n from counted)
    from filtered f
    left join lateral (
      select e.proposed
        from item_edits e
       where e.item_id = f.id and e.status = 'pending'
       order by e.submitted_at desc
       limit 1) pe on true
   where p_after_id is null or (f.sort_order, f.id) > (p_after_sort, p_after_id)
   order by f.sort_order, f.id
   limit greatest(1, least(coalesce(p_limit, 8), 50));
end $$;

-- the dropped function took its grants with it: signed-in callers only, never
-- anonymous
revoke execute on function vendor_menu_page(uuid, uuid, text, int, uuid, int) from public;
do $grants$ begin
  if exists (select 1 from pg_roles where rolname = 'anon') then
    revoke execute on function vendor_menu_page(uuid, uuid, text, int, uuid, int) from anon;
  end if;
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    grant execute on function vendor_menu_page(uuid, uuid, text, int, uuid, int) to authenticated;
  end if;
end $grants$;

-- The ceiling is a setting (AGENTS.md rule 5), not a constant. Sixty is enough
-- for a vendor photographing a whole menu and replacing a few, and low enough
-- that a loop is stopped. A refused upload does not eat the allowance: the
-- count is put back, so a vendor who hits the ceiling is not also locked out of
-- the next day's first attempt.
insert into settings (key, value, description) values
  ('item_photos_per_day', '60'::jsonb, 'Item pictures one account may upload per UTC day')
on conflict (key) do nothing;

-- every seeded setting needs a rule, or update_settings refuses it as an
-- unknown_setting and the admin screen cannot edit it (0049, and the suite's
-- 042_admin_settings).
insert into setting_rules (key, kind, min_value, max_value, options, nullable) values
  ('item_photos_per_day', 'int', 1, 500, null, false)
on conflict (key) do nothing;

create table if not exists item_photo_uploads (
  account uuid not null,
  day date not null,
  uploads int not null default 0,
  primary key (account, day)
);
alter table item_photo_uploads enable row level security;
revoke all on table item_photo_uploads from public, anon, authenticated;
-- readable as empty, never writable: no policy means no row is visible and no
-- row can be written, whatever the grant says
grant select on table item_photo_uploads to anon, authenticated, service_role;

create or replace function item_photo_reserve_upload() returns jsonb
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_account uuid := (select auth.uid());
  v_day date := (now() at time zone 'utc')::date;
  v_ceiling int;
  v_used int;
begin
  if v_account is null then
    raise exception 'item_photo_upload:not_signed_in' using errcode = 'P0001';
  end if;

  select coalesce((value #>> '{}')::int, 60) into v_ceiling
    from settings where key = 'item_photos_per_day';
  v_ceiling := coalesce(v_ceiling, 60);

  insert into item_photo_uploads (account, day, uploads) values (v_account, v_day, 1)
  on conflict (account, day) do update set uploads = item_photo_uploads.uploads + 1
  returning uploads into v_used;

  if v_used > v_ceiling then
    update item_photo_uploads set uploads = uploads - 1
     where account = v_account and day = v_day;
    return jsonb_build_object('allowed', false, 'used', v_ceiling, 'ceiling', v_ceiling);
  end if;
  return jsonb_build_object('allowed', true, 'used', v_used, 'ceiling', v_ceiling);
end $$;

revoke execute on function item_photo_reserve_upload() from public, anon;
grant execute on function item_photo_reserve_upload() to authenticated;
