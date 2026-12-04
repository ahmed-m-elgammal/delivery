-- 0046: the card carries the branch a customer collects from, and the pin
-- comes from the same branch. Rolls back.
-- the single-session runner can hand this file the role the previous test
-- left set; this test needs the owner for its fixtures.
reset role;
begin;
insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('fa000000-0000-4000-8000-00000000000a', 'restaurant', 'pp-a', '{"ar": "أ"}', 'active', 'platform_riders'),
  ('fa000000-0000-4000-8000-00000000000b', 'restaurant', 'pp-nobranch', '{"ar": "ب"}', 'active', 'platform_riders');
insert into vendor_branches (vendor_id, name, address, phones, prep_time_min, created_at, location) values
  ('fa000000-0000-4000-8000-00000000000a', 'Downtown', '12 Nile street, building 3',
   array['0225550000'], 20, now() - interval '10 days', ST_GeogFromText('SRID=4326;POINT(31.24 30.04)')),
  ('fa000000-0000-4000-8000-00000000000a', 'Newer', '99 Other street',
   array['0225559999'], 25, now(), ST_GeogFromText('SRID=4326;POINT(31.30 30.10)'));

select t_assert((select branch_name from catalog_vendor_cards('fa000000-0000-4000-8000-00000000000a')) = 'Downtown',
  'the card carries the branch place_order picks (the oldest active one)');
select t_assert((select branch_address from catalog_vendor_cards('fa000000-0000-4000-8000-00000000000a')) = '12 Nile street, building 3',
  'the card carries the street and building');
select t_assert((select branch_phones from catalog_vendor_cards('fa000000-0000-4000-8000-00000000000a')) = array['0225550000'],
  'the card carries the branch phone');
select t_assert((select branch_id is not null from catalog_vendor_cards('fa000000-0000-4000-8000-00000000000a')),
  'the card carries the branch id');
select t_assert((select branch_name is null from catalog_vendor_cards('fa000000-0000-4000-8000-00000000000b')),
  'a vendor with no branch has no pickup point');

select t_assert(
  case when exists (select 1 from pg_extension where extname = 'postgis') then
    (vendor_branch_pin('fa000000-0000-4000-8000-00000000000a') ->> 'lat')::numeric between 30.03 and 30.05
  else
    vendor_branch_pin('fa000000-0000-4000-8000-00000000000a') is null
  end,
  'the pin comes from the same branch, or is null without PostGIS');
select t_assert(vendor_branch_pin('fa000000-0000-4000-8000-00000000000b') is null,
  'a vendor with no branch has no pin');
rollback;
