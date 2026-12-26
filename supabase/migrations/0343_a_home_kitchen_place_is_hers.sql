-- 0343: a home kitchen's place is hers.
--
-- Ali's rule, 26 Dec 2026: a customer sees her name, her photo and her food, and
-- never where she cooks. Four reads leak it today, and this migration closes
-- all four at the source:
--
--   1. vendor_branches was readable by anyone (0017: branches_read using true),
--      over a row that carries address, phones and a map point. The policy now
--      answers nothing for a home kitchen's branch unless the caller is her
--      staff or an admin.
--   2. catalog_vendor_cards returned branch_address, branch_phones, lat, lon and
--      distance_m for every shop (0228). The card now answers null for those
--      five on a home kitchen and keeps every field a customer browses by.
--   3. the shop page read vendor_branches directly. vendor_public_branch is the
--      one call it can make: name, hours and prep time for anyone, and the
--      address and phones only for a shop that is not hidden.
--   4. pickup: the cart offers it for any single-vendor cart and prints her
--      street. The refusal is the app's, in the same change, and the server's in
--      0344.
--
-- The rider is untouched: rider_card_json is security definer (0084) and reads
-- the branch row itself, so the person collecting the food still gets the door.

-- The rule, in one place, so every read asks the same question.
create or replace function vendor_hides_place(p_vendor_id uuid)
returns boolean
language sql stable security definer set search_path = public, pg_temp as $$
  select exists (select 1 from vendors v
                  where v.id = p_vendor_id and v.type_code = 'home_kitchen')
$$;
comment on function vendor_hides_place(uuid) is
  'True for a home kitchen (0342): her branch address, phones and point are hers alone (0343).';

-- 1. the table
drop policy if exists branches_read on vendor_branches;
create policy branches_read on vendor_branches for select using (
  not vendor_hides_place(vendor_id) or is_vendor_member(vendor_id) or is_admin()
);

-- 2. the card
alter function catalog_vendor_cards(uuid, double precision, double precision)
  rename to catalog_vendor_cards_place;
revoke execute on function catalog_vendor_cards_place(uuid, double precision, double precision) from public;
do $g$ begin
  if exists (select 1 from pg_roles where rolname = 'anon') then
    execute 'revoke execute on function catalog_vendor_cards_place(uuid, double precision, double precision) from anon';
  end if;
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    execute 'revoke execute on function catalog_vendor_cards_place(uuid, double precision, double precision) from authenticated';
  end if;
end $g$;

create or replace function catalog_vendor_cards(
  p_vendor_id uuid default null,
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
  lat double precision,
  lon double precision,
  distance_m double precision
)
language sql stable security definer set search_path = public, pg_temp as $$
  -- 0343: every field a customer browses by, and null for the five that say
  -- where she cooks.
  select
    c.vendor_id,
    c.type_code,
    c.name,
    c.description,
    c.logo_key,
    c.cover_key,
    c.delivery_mode,
    c.is_busy,
    c.is_open,
    c.next_open_at,
    c.next_open_local,
    c.prep_time_min,
    c.from_fee,
    c.recent_orders,
    c.is_new,
    c.category_names,
    c.branch_id,
    c.branch_name,
    case when c.type_code = 'home_kitchen' then null else c.branch_address end as branch_address,
    case when c.type_code = 'home_kitchen' then null else c.branch_phones end as branch_phones,
    case when c.type_code = 'home_kitchen' then null else c.lat end as lat,
    case when c.type_code = 'home_kitchen' then null else c.lon end as lon,
    case when c.type_code = 'home_kitchen' then null else c.distance_m end as distance_m
  from catalog_vendor_cards_place(p_vendor_id, p_near_lat, p_near_lon) c
$$;

revoke execute on function catalog_vendor_cards(uuid, double precision, double precision) from public;
grant execute on function catalog_vendor_cards(uuid, double precision, double precision) to anon, authenticated;

-- 3. the shop page's one read
create or replace function vendor_public_branch(p_vendor_id uuid)
returns table (
  branch_id uuid,
  name text,
  address text,
  address_i18n jsonb,
  phones text[],
  prep_time_min int,
  is_hidden boolean
)
language sql stable security definer set search_path = public, pg_temp as $$
  select b.id,
         b.name,
         case when vendor_hides_place(b.vendor_id) then null else b.address end,
         case when vendor_hides_place(b.vendor_id) then null else b.address_i18n end,
         case when vendor_hides_place(b.vendor_id) then null else b.phones end,
         b.prep_time_min,
         vendor_hides_place(b.vendor_id)
    from vendor_branches b
   where b.vendor_id = p_vendor_id
     and b.is_active
   order by b.created_at, b.id
$$;
comment on function vendor_public_branch(uuid) is
  'The shop page''s branch read (0343): name, hours and prep time for anyone; address and phones null for a home kitchen, whose place is hers.';

revoke execute on function vendor_public_branch(uuid) from public;
grant execute on function vendor_public_branch(uuid) to anon, authenticated;
