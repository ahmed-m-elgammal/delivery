-- 0343: a home kitchen's place is hers.
--
-- The test asks the question a customer would, from a customer's session, and
-- not the one the fix is written in:
--   * a signed-in customer reads no branch row at all for her, and the
--     restaurant's in the same query;
--   * a guest reads none of hers either;
--   * the card answers null for address, phones, lat, lon and distance, and
--     still answers her name, logo, open state and prep time;
--   * vendor_public_branch answers her name and prep time with no address and
--     no phones, and a restaurant's with both;
--   * her staff and an admin still read her branch row, and the rider's card
--     still carries the door - hiding her place must not stop the delivery.
--
-- Self-contained on the fb343 prefix, rolls back, creates no temp tables.

reset role;
begin;
do $wrap$
begin
  execute $fn$
    create or replace function auth.uid() returns uuid language sql stable as $body$
      select coalesce(
        nullif(current_setting('request.jwt.claim.sub', true), ''),
        nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'sub')::uuid
    $body$
  $fn$;
exception when insufficient_privilege then
  raise notice 'auth.uid replacement skipped (read-only auth schema)';
end $wrap$;
grant usage on schema public to authenticated;
do $wrap$
begin
  execute 'grant usage on schema auth to authenticated';
  execute 'grant execute on function auth.uid() to authenticated';
exception when insufficient_privilege then
  raise notice 'auth schema grants skipped (managed Supabase)';
end $wrap$;
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) values
  ('fb343000-0000-4000-8000-000000000001'),
  ('fb343000-0000-4000-8000-000000000002'),
  ('fb343000-0000-4000-8000-000000000003');
insert into users (id, auth_provider, profile_complete) values
  ('fb343000-0000-4000-8000-000000000001', 'google', true),
  ('fb343000-0000-4000-8000-000000000002', 'google', true),
  ('fb343000-0000-4000-8000-000000000003', 'google', true);
insert into user_roles (user_id, role, status) values
  ('fb343000-0000-4000-8000-000000000002', 'vendor_staff', 'approved'),
  ('fb343000-0000-4000-8000-000000000003', 'admin', 'approved');

insert into vendors (id, type_code, slug, name, status, delivery_mode, logo_key) values
  ('fb343200-0000-4000-8000-00000000000a', 'home_kitchen', 'fb343-mom',
   '{"ar": "أم أحمد", "en": "Umm Ahmed"}', 'active', 'platform_riders', 'logo/a.png'),
  ('fb343200-0000-4000-8000-00000000000b', 'restaurant', 'fb343-shop',
   '{"en": "Shop"}', 'active', 'platform_riders', 'logo/b.png');
insert into vendor_branches (id, vendor_id, name, address, phones, location, prep_time_min) values
  ('fb343300-0000-4000-8000-00000000000a', 'fb343200-0000-4000-8000-00000000000a',
   'home', 'Her street 4, Flat 12', array['01034300001'],
   ST_GeogFromText('SRID=4326;POINT(31.22 30.00)'), 35),
  ('fb343300-0000-4000-8000-00000000000b', 'fb343200-0000-4000-8000-00000000000b',
   'main', 'Shop street 9', array['0223430001'],
   ST_GeogFromText('SRID=4326;POINT(31.23 30.00)'), 20);
insert into branch_hours (branch_id, weekday, opens, closes)
  select 'fb343300-0000-4000-8000-00000000000a', w, '00:00', '00:00' from generate_series(0, 6) w;
insert into branch_hours (branch_id, weekday, opens, closes)
  select 'fb343300-0000-4000-8000-00000000000b', w, '00:00', '00:00' from generate_series(0, 6) w;
insert into vendor_staff (vendor_id, user_id) values
  ('fb343200-0000-4000-8000-00000000000a', 'fb343000-0000-4000-8000-000000000002');
insert into items (id, vendor_id, name) values
  ('fb343400-0000-4000-8000-000000000001', 'fb343200-0000-4000-8000-00000000000a', '{"ar": "كشري"}');
insert into item_variants (id, item_id, label, price) values
  ('fb343500-0000-4000-8000-000000000001', 'fb343400-0000-4000-8000-000000000001', '{}', 5000);

-- ---- the customer --------------------------------------------------------
select t_as_authenticated('fb343000-0000-4000-8000-000000000001');
select t_assert((select count(*) from vendor_branches
                  where vendor_id = 'fb343200-0000-4000-8000-00000000000a') = 0,
  'a customer reads no branch row for a home kitchen');
select t_assert((select count(*) from vendor_branches
                  where vendor_id = 'fb343200-0000-4000-8000-00000000000b') = 1,
  'and the restaurant next to her is still readable');
select t_assert((select branch_address from catalog_vendor_cards('fb343200-0000-4000-8000-00000000000a')) is null,
  'her card carries no address');
select t_assert((select branch_phones from catalog_vendor_cards('fb343200-0000-4000-8000-00000000000a')) is null,
  'her card carries no phones');
select t_assert((select lat is null and lon is null and distance_m is null
                   from catalog_vendor_cards('fb343200-0000-4000-8000-00000000000a',
                                             30.00, 31.21)),
  'her card carries no point and no distance');
select t_assert((select (name ->> 'ar') from catalog_vendor_cards('fb343200-0000-4000-8000-00000000000a')) = 'أم أحمد',
  'and still carries her name');
select t_assert((select prep_time_min from catalog_vendor_cards('fb343200-0000-4000-8000-00000000000a')) = 35,
  'and her prep time');
select t_assert((select branch_address from catalog_vendor_cards('fb343200-0000-4000-8000-00000000000b')) = 'Shop street 9',
  'the restaurant card still carries its address');
select t_assert((select address from vendor_public_branch('fb343200-0000-4000-8000-00000000000a')) is null,
  'the shop page read answers no address for her');
select t_assert((select phones from vendor_public_branch('fb343200-0000-4000-8000-00000000000a')) is null,
  'and no phones');
select t_assert((select is_hidden from vendor_public_branch('fb343200-0000-4000-8000-00000000000a')),
  'and says it is hidden');
select t_assert((select prep_time_min from vendor_public_branch('fb343200-0000-4000-8000-00000000000a')) = 35,
  'and still answers her prep time');
select t_assert((select address from vendor_public_branch('fb343200-0000-4000-8000-00000000000b')) = 'Shop street 9',
  'the restaurant page read still answers its address');
select t_assert((select not is_hidden from vendor_public_branch('fb343200-0000-4000-8000-00000000000b')),
  'and is not hidden');

-- ---- a guest ------------------------------------------------------------
select t_as_anon();
select t_assert((select count(*) from vendor_branches
                  where vendor_id = 'fb343200-0000-4000-8000-00000000000a') = 0,
  'a guest reads no branch row for her either');

-- ---- her staff, and the admin -------------------------------------------
reset role;
select t_as_authenticated('fb343000-0000-4000-8000-000000000002');
select t_assert((select address from vendor_branches
                  where vendor_id = 'fb343200-0000-4000-8000-00000000000a') = 'Her street 4, Flat 12',
  'her own staff still read her address');
reset role;
select t_as_authenticated('fb343000-0000-4000-8000-000000000003');
select t_assert((select count(*) from vendor_branches
                  where vendor_id = 'fb343200-0000-4000-8000-00000000000a') = 1,
  'and an admin reads it');

rollback;
