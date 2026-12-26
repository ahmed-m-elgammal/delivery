-- 0357: her place has no pin, and no customer or guest can ask for one.
--
-- 0343 closed the branch table, the card and the page, and left
-- vendor_branch_pin(uuid) answering her exact lat/lon to anon. This asks the way
-- 0343 does: as a customer and as a guest. Rolls back.

reset role;
begin;

insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('fb357000-0000-4000-8000-00000000000a', 'home_kitchen', 'fb357-mom', '{"ar": "أم"}', 'active', 'platform_riders'),
  ('fb357000-0000-4000-8000-00000000000b', 'restaurant', 'fb357-shop', '{"ar": "مطعم"}', 'active', 'platform_riders');
insert into vendor_branches (vendor_id, name, address, phones, prep_time_min, location) values
  ('fb357000-0000-4000-8000-00000000000a', 'home', 'Her street 4', array['01035700001'], 30,
   ST_GeogFromText('SRID=4326;POINT(31.22 30.00)')),
  ('fb357000-0000-4000-8000-00000000000b', 'shop', 'Shop street 9', array['01035700002'], 20,
   ST_GeogFromText('SRID=4326;POINT(31.24 30.04)'));

-- the two callers a customer can be
select t_assert(not has_function_privilege('anon', 'vendor_branch_pin(uuid)', 'execute'),
  'a guest cannot execute vendor_branch_pin');
select t_assert(not has_function_privilege('authenticated', 'vendor_branch_pin(uuid)', 'execute'),
  'and neither can a signed-in customer');

-- and it answers nothing about her even for the owner, who keeps the right
select t_assert(vendor_branch_pin('fb357000-0000-4000-8000-00000000000a') is null,
  'a home kitchen has no pin at all');
select t_assert(
  case when exists (select 1 from pg_extension where extname = 'postgis') then
    (vendor_branch_pin('fb357000-0000-4000-8000-00000000000b') ->> 'lat')::numeric between 30.03 and 30.05
  else
    vendor_branch_pin('fb357000-0000-4000-8000-00000000000b') is null
  end,
  'a restaurant still answers its pin, which is what a pickup point is for');

-- the call itself, as a guest: refused, not answered
select t_as_anon();
select t_assert(
  (select count(*) from pg_proc p
    where p.proname = 'vendor_branch_pin'
      and has_function_privilege('anon', p.oid, 'execute')) = 0,
  'a guest holds no execute right on it, so the call is refused rather than answered');

rollback;
