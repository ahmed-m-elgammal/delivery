-- 0341: a shop says what it is offering, and an admin approves it before a
-- customer reads it.
--
-- What was missing. Home has no per-vendor offer and never had one:
-- catalog_vendor_cards returns no promo column, and Vendor.promoEn/promoAr in
-- the app are filled by fixtures only. The only offer in the system is
-- offer_popups (0048), one announcement for the whole app.
--
-- Why a table and not a column on vendors. An offer has a life (it starts and
-- ends by itself), an author and a reviewer, and Ali's rule for anything a
-- customer acts on is that an admin approves it before it goes live, exactly
-- like a menu price. vendors.attributes is an untyped bag the card read does
-- not even return, so a claim kept there would be unreviewed and invisible.
--
-- Why a review and not "the admin writes it, done". A price change reaches a
-- customer only through item_edits and approve_item_edit (0032/0052). An offer
-- is the same kind of claim, so it takes the same shape: the vendor submits a
-- pending row from its dashboard, an admin approves or rejects it in the
-- approvals queue, and only an approved row inside its window is ever read by
-- the app. An admin can also author one directly from the vendors screen, which
-- is the same submit plus the same approve.
--
-- One live offer per shop, enforced when the second one is approved rather than
-- by rewriting the first: an admin who wants a new claim ends the old one or
-- lets it expire. Nothing here deletes history.
--
-- The label is jsonb {ar, en} with both sides required, the same shape and the
-- same reason as offer_popups and vendor names: a customer never reads an empty
-- line in their own language. Length is capped so the rail cannot be made to
-- carry a paragraph.
--
-- catalog_vendor_cards gains offer_label and offer_ends_at, dropped and
-- recreated the way 0189 and 0228 already did for cover_key and the map point.
-- One read, so the rail needs no second round trip and no join in a widget.
--
-- Errors are P0001 with 'offer:<code>' so the dashboards map a code to a
-- localized line and never show server text:
--   not_signed_in, not_your_vendor, label_needs_both_languages,
--   invalid_window, already_over, not_found, already_reviewed,
--   one_live_offer_per_shop

create table vendor_offers (
  id uuid primary key default gen_random_uuid(),
  vendor_id uuid not null references vendors (id) on delete cascade,
  label jsonb not null,
  starts_at timestamptz not null default now(),
  ends_at timestamptz not null,
  status text not null default 'pending'
    check (status in ('pending', 'approved', 'rejected')),
  submitted_by uuid references users (id),
  submitted_at timestamptz not null default now(),
  reviewed_by uuid references users (id),
  reviewed_at timestamptz,
  review_note text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint vendor_offers_window check (ends_at > starts_at),
  -- both languages, and short enough to be one line on a card
  constraint vendor_offers_label check (
    jsonb_typeof(label) = 'object'
    and length(btrim(coalesce(label ->> 'ar', ''))) between 1 and 60
    and length(btrim(coalesce(label ->> 'en', ''))) between 1 and 60
  )
);

create trigger vendor_offers_updated_at before update on vendor_offers
  for each row execute function set_updated_at();

-- the read asks per vendor for the live approved row
create index vendor_offers_live_idx on vendor_offers (vendor_id, ends_at desc)
  where status = 'approved';
-- the approvals queue asks for pending rows oldest first
create index vendor_offers_pending_idx on vendor_offers (submitted_at)
  where status = 'pending';

alter table vendor_offers enable row level security;

-- An admin reads every row to review it, a vendor's own staff read theirs, and
-- nobody else reads the table at all: a customer gets the live approved label
-- through catalog_vendor_cards, which is security definer. Writes are functions
-- only, so a vendor cannot approve its own claim and cannot edit a reviewed one.
create policy vendor_offers_admin_read on vendor_offers for select using (is_admin());
create policy vendor_offers_staff_read on vendor_offers for select
  using (is_vendor_member(vendor_id));

create or replace function submit_vendor_offer(
  p_vendor_id uuid,
  p_label jsonb,
  p_starts_at timestamptz,
  p_ends_at timestamptz
) returns uuid
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_id uuid;
  v_uid uuid := (select auth.uid());
begin
  if v_uid is null then
    raise exception 'offer:not_signed_in' using errcode = 'P0001';
  end if;
  if p_vendor_id is null or not (is_vendor_member(p_vendor_id) or is_admin()) then
    raise exception 'offer:not_your_vendor' using errcode = 'P0001';
  end if;
  if p_label is null or jsonb_typeof(p_label) is distinct from 'object'
     or btrim(coalesce(p_label ->> 'ar', '')) = ''
     or btrim(coalesce(p_label ->> 'en', '')) = '' then
    raise exception 'offer:label_needs_both_languages' using errcode = 'P0001';
  end if;
  if p_starts_at is null or p_ends_at is null or p_ends_at <= p_starts_at then
    raise exception 'offer:invalid_window' using errcode = 'P0001';
  end if;
  if p_ends_at <= now() then
    raise exception 'offer:already_over' using errcode = 'P0001';
  end if;

  insert into vendor_offers (vendor_id, label, starts_at, ends_at, submitted_by)
  values (
    p_vendor_id,
    jsonb_build_object('ar', btrim(p_label ->> 'ar'), 'en', btrim(p_label ->> 'en')),
    p_starts_at, p_ends_at, v_uid)
  returning id into v_id;

  insert into audit_log (actor_id, action, table_name, row_id, diff)
  values (v_uid, 'vendor_offer_submitted', 'vendor_offers', v_id::text,
          jsonb_build_object('vendor_id', p_vendor_id, 'label', p_label,
                             'starts_at', p_starts_at, 'ends_at', p_ends_at));
  return v_id;
end $$;

revoke execute on function submit_vendor_offer(uuid, jsonb, timestamptz, timestamptz) from public;
grant execute on function submit_vendor_offer(uuid, jsonb, timestamptz, timestamptz) to authenticated;

-- The one decision on a claim. Approving is the admin's, the same way
-- approve_item_edit is, and it refuses to put a second live claim on a shop.
create or replace function review_vendor_offer(
  p_offer_id uuid,
  p_approve boolean,
  p_note text default null
) returns text
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_offer vendor_offers%rowtype;
  v_uid uuid := (select auth.uid());
  v_status text;
begin
  if not is_admin() then
    raise exception 'offer:only_an_admin_reviews' using errcode = '42501';
  end if;
  select * into v_offer from vendor_offers where id = p_offer_id for update;
  if not found then
    raise exception 'offer:not_found' using errcode = 'P0002';
  end if;
  if v_offer.status <> 'pending' then
    raise exception 'offer:already_reviewed' using errcode = 'P0001';
  end if;
  if p_approve and v_offer.ends_at <= now() then
    raise exception 'offer:already_over' using errcode = 'P0001';
  end if;
  if p_approve and exists (
    select 1 from vendor_offers o
     where o.vendor_id = v_offer.vendor_id
       and o.id <> v_offer.id
       and o.status = 'approved'
       and o.ends_at > now()) then
    raise exception 'offer:one_live_offer_per_shop' using errcode = 'P0001';
  end if;

  v_status := case when p_approve then 'approved' else 'rejected' end;
  update vendor_offers
     set status = v_status,
         reviewed_by = v_uid,
         reviewed_at = now(),
         review_note = nullif(btrim(coalesce(p_note, '')), '')
   where id = p_offer_id;

  insert into audit_log (actor_id, action, table_name, row_id, diff)
  values (v_uid, 'vendor_offer_' || v_status, 'vendor_offers', p_offer_id::text,
          jsonb_build_object('vendor_id', v_offer.vendor_id, 'label', v_offer.label,
                             'note', p_note));
  return v_status;
end $$;

revoke execute on function review_vendor_offer(uuid, boolean, text) from public;
grant execute on function review_vendor_offer(uuid, boolean, text) to authenticated;

-- 0228's shape with the live offer beside the card's other facts.
drop function if exists catalog_vendor_cards(uuid, double precision, double precision);

create function catalog_vendor_cards(
  p_vendor_id uuid default null,
  -- the customer's own point, for the distance each pin shows. Null means
  -- no distance, which is what the home list asks for.
  p_near_lat double precision default null,
  p_near_lon double precision default null
)
returns table (
  vendor_id uuid,
  type_code text,
  name jsonb,
  description jsonb,
  logo_key text,
  cover_key text,
  delivery_mode text,
  is_busy boolean,
  is_open boolean,
  next_open_at timestamptz,
  next_open_local timestamp,
  prep_time_min int,
  from_fee bigint,
  recent_orders bigint,
  is_new boolean,
  category_names jsonb,
  branch_id uuid,
  branch_name text,
  branch_address text,
  branch_phones text[],
  -- the branch's own point, and how far it is from p_near_*. Both are null
  -- when the branch has no location, and distance_m is null when no point
  -- was given: a map pin without a position is not a pin.
  lat double precision,
  lon double precision,
  distance_m double precision,
  -- the live approved offer, so the rail needs no second read. Null
  -- when the shop has none, which is the case the rail hides on.
  offer_label jsonb,
  offer_ends_at timestamptz
)
language sql stable security definer set search_path = public, pg_temp as $$
  with clock as (
    select now() as ts,
           (now() at time zone 'Africa/Cairo') as local_ts
  ),
  hours as (
    -- every active branch's rows as concrete [start, end) instants, for the
    -- day before today up to a week ahead, in Cairo time
    select b.vendor_id, b.id as branch_id,
           ((d.day + h.opens) at time zone 'Africa/Cairo') as starts_at,
           ((d.day + h.closes
              + case when h.closes <= h.opens then interval '1 day' else interval '0' end)
             at time zone 'Africa/Cairo') as ends_at
      from vendor_branches b
      join branch_hours h on h.branch_id = b.id
      cross join clock c
      cross join lateral (
        select (date_trunc('day', c.local_ts) + (n || ' day')::interval) as day
          from generate_series(-1, 7) n) d
     where b.is_active
       and extract(dow from d.day)::int = h.weekday
  ),
  -- next opening: the first moment after now inside an hours window and
  -- outside every closure. A window that starts (or is running) under a
  -- closure opens when that closure ends, if the window is still running.
  -- Null for a vendor that is open now.
  next_open as (
    select w.vendor_id, min(w.eff) as at
      from (
        select h.vendor_id, h.ends_at,
               coalesce((select max(x.ends_at) from branch_closures x
                          where x.branch_id = h.branch_id
                            and x.starts_at <= greatest(h.starts_at, c.ts)
                            and greatest(h.starts_at, c.ts) < x.ends_at),
                        greatest(h.starts_at, c.ts)) as eff
          from hours h cross join clock c
         where h.ends_at > c.ts
      ) w cross join clock c
     where w.eff > c.ts and w.eff < w.ends_at
     group by w.vendor_id
  ),
  prep as (
    select vendor_id, min(prep_time_min) as minutes
      from vendor_branches where is_active group by vendor_id
  ),
  popular as (
    -- real orders only: parts whose current step is not a cancel or reject
    -- step in the status config (status is data, AGENTS.md rule 6)
    select p.vendor_id, count(*) as n
      from order_parts p
      join status_steps st on st.flow_code = p.flow_code and st.code = p.status_code
      cross join clock c
     where st.kind = 'normal' and p.created_at >= c.ts
           - make_interval(days => coalesce(setting_num('popular_window_days'), 30)::int)
     group by p.vendor_id
  )
  select v.id, v.type_code, v.name, v.description, v.logo_key, v.cover_key,
         v.delivery_mode, vendor_is_busy(v.id, c.ts) as is_busy,
         oo.open_now as is_open,
         case when not oo.open_now then n.at end as next_open_at,
         -- the same instant as Cairo wall-clock time, so a phone in another
         -- time zone still shows the opening time the vendor means
         case when not oo.open_now then n.at at time zone 'Africa/Cairo' end
           as next_open_local,
         pr.minutes as prep_time_min,
         setting_num('base_delivery_fee')::bigint as from_fee,
         coalesce(po.n, 0) as recent_orders,
         v.created_at >= c.ts
           - make_interval(days => coalesce(setting_num('new_vendor_days'), 14)::int) as is_new,
         -- the card's category line, so the app needs no second query
         (select coalesce(jsonb_agg(ct.name order by ct.sort_order, ct.id), '[]'::jsonb)
            from categories ct where ct.vendor_id = v.id and ct.is_active) as category_names,
         -- the branch a customer collects from (0046): the same one place_order
         -- picks (oldest active), so the card and the order cannot disagree
         br.id as branch_id,
         br.name as branch_name,
         br.address as branch_address,
         br.phones as branch_phones,
         -- geography is lon/lat, so x is the longitude and y the latitude
         case when br.location is null then null
              else st_y(br.location::geometry) end as lat,
         case when br.location is null then null
              else st_x(br.location::geometry) end as lon,
         case when br.location is null
                   or p_near_lat is null or p_near_lon is null then null
              else st_distance(
                     br.location,
                     st_setsrid(st_makepoint(p_near_lon, p_near_lat), 4326)::geography)
         end as distance_m,
         ofr.label as offer_label,
         ofr.ends_at as offer_ends_at
    from vendors v
    left join lateral (
      select b.id, b.name, b.address, b.phones, b.location
        from vendor_branches b
       where b.vendor_id = v.id and b.is_active
       order by b.created_at, b.id limit 1) br on true
    cross join clock c
    cross join lateral (select vendor_is_open(v.id, c.ts) as open_now) oo
    left join next_open n on n.vendor_id = v.id
    left join prep pr on pr.vendor_id = v.id
    left join popular po on po.vendor_id = v.id
    -- the shop's live claim: approved by an admin and inside its window.
    -- One per shop is enforced when it is approved, so this is the row,
    -- not a pick between rows.
    left join lateral (
      select o.label, o.ends_at
        from vendor_offers o
       where o.vendor_id = v.id
         and o.status = 'approved'
         and o.starts_at <= c.ts
         and o.ends_at > c.ts
       order by o.starts_at desc, o.created_at desc
       limit 1) ofr on true
   where v.status = 'active' and not v.is_test
     and (p_vendor_id is null or v.id = p_vendor_id)
   order by v.created_at, v.id
$$;

revoke execute on function catalog_vendor_cards(uuid, double precision, double precision) from public;
grant execute on function catalog_vendor_cards(uuid, double precision, double precision) to anon, authenticated;
