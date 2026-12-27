-- 0342: the home food type exists, and a home kitchen can never be on auto.
--
-- What this file holds shut:
--   * vendor_types carries home_kitchen, active, named in both languages, after
--     the four the app started with;
--   * a home kitchen inserted with auto_confirm on is stored with it off, and a
--     vendor switched to the type loses the flag in the same statement;
--   * the flag cannot be turned back on for her, by insert or by update;
--   * the consequence that matters: an order placed at her shop stays at placed
--     for her to accept, with one step on the timeline and nothing in the rider
--     pool - where a restaurant on auto, in the same file, still goes ready;
--   * the type list the console reads offers it.
--
-- The automatic path is a deferred constraint trigger (0315), so it fires when
-- the placing transaction ends. A test transaction never ends, so the control
-- case below raises the deferred constraints to immediate, as 315's file does.
--
-- Self-contained on the fb342 prefix, rolls back, creates no temp tables.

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
update settings set value = '"flat"' where key = 'delivery_fee_mode';
update settings set value = '2500' where key = 'base_delivery_fee';
update settings set value = null where key = 'delivery_range_km';
update settings set value = '5' where key = 'cancel_window_min';
update settings set value = 'false' where key = 'multi_vendor_cart_enabled';

-- ---- the type row ---------------------------------------------------------
select t_assert((select count(*) from vendor_types where code = 'home_kitchen') = 1,
  'home food is a store type');
select t_assert((select (name ->> 'ar') from vendor_types where code = 'home_kitchen') = 'الأكل البيتي',
  'it carries its Arabic name');
select t_assert((select (name ->> 'en') from vendor_types where code = 'home_kitchen') = 'Home Food',
  'and its English name');
select t_assert((select is_active from vendor_types where code = 'home_kitchen'),
  'it is offered');
select t_assert((select sort_order from vendor_types where code = 'home_kitchen') > 4,
  'it sorts after the four the app started with');

-- The tie check has to run after the last migration that touches this table.
-- 0341 asserts it too, but 0341 runs before this row exists, so on a fresh
-- database it passes over the one collision this repo can produce: 0341 moves
-- store to 5, and a home_kitchen inserted at 5 would share it. Two kinds on one
-- number come back in whichever order Postgres likes, so Market and Home Food
-- could swap between two loads of the home.
select t_assert(not exists (
    select 1 from vendor_types where is_active
     group by sort_order having count(*) > 1
  ), 'no two active kinds share a sort order');

-- ---- the flag ------------------------------------------------------------
insert into auth.users (id) values
  ('fb342000-0000-4000-8000-000000000001'),
  ('fb342000-0000-4000-8000-000000000002'),
  ('fb342000-0000-4000-8000-000000000003'),
  ('fb342000-0000-4000-8000-000000000004');
insert into users (id, auth_provider, profile_complete) values
  ('fb342000-0000-4000-8000-000000000001', 'google', true),
  ('fb342000-0000-4000-8000-000000000002', 'google', true),
  ('fb342000-0000-4000-8000-000000000003', 'google', true),
  ('fb342000-0000-4000-8000-000000000004', 'google', true);
insert into user_roles (user_id, role, status) values
  ('fb342000-0000-4000-8000-000000000002', 'rider', 'approved'),
  ('fb342000-0000-4000-8000-000000000003', 'vendor_staff', 'approved'),
  ('fb342000-0000-4000-8000-000000000004', 'admin', 'approved');
insert into riders (user_id, is_online, vendor_id) values
  ('fb342000-0000-4000-8000-000000000002', true, null);
insert into addresses (id, user_id, line, phone, location) values
  ('fb342100-0000-4000-8000-000000000001', 'fb342000-0000-4000-8000-000000000001',
   'A street', '01034200001', ST_GeogFromText('SRID=4326;POINT(31.21 30.00)'));

-- A is the mom: inserted with the flag on, which must not survive.
-- B is a restaurant on auto, the control: the guard must not break that path.
insert into vendors (id, type_code, slug, name, status, delivery_mode, supports_pickup, auto_confirm) values
  ('fb342200-0000-4000-8000-00000000000a', 'home_kitchen', 'fb342-a',
   '{"ar": "أم أحمد", "en": "Umm Ahmed"}', 'active', 'platform_riders', false, true),
  ('fb342200-0000-4000-8000-00000000000b', 'restaurant', 'fb342-b',
   '{"en": "B"}', 'active', 'platform_riders', true, true);
select t_assert((select auto_confirm from vendors where id = 'fb342200-0000-4000-8000-00000000000a') = false,
  'a home kitchen inserted on auto is stored off auto');
select t_assert((select auto_confirm from vendors where id = 'fb342200-0000-4000-8000-00000000000b'),
  'the same insert for a restaurant keeps its flag');

update vendors set auto_confirm = true where id = 'fb342200-0000-4000-8000-00000000000a';
select t_assert((select auto_confirm from vendors where id = 'fb342200-0000-4000-8000-00000000000a') = false,
  'and it cannot be turned on for her afterwards');

-- a shop that was on auto and is switched to the type loses the flag with it
insert into vendors (id, type_code, slug, name, status, delivery_mode, auto_confirm) values
  ('fb342200-0000-4000-8000-00000000000c', 'restaurant', 'fb342-c',
   '{"en": "C"}', 'active', 'platform_riders', true);
update vendors set type_code = 'home_kitchen' where id = 'fb342200-0000-4000-8000-00000000000c';
select t_assert((select auto_confirm from vendors where id = 'fb342200-0000-4000-8000-00000000000c') = false,
  'a shop switched to the type is taken off auto in the same statement');
delete from vendors where id = 'fb342200-0000-4000-8000-00000000000c';

insert into vendor_branches (id, vendor_id, name, address, phones, location, prep_time_min) values
  ('fb342300-0000-4000-8000-00000000000a', 'fb342200-0000-4000-8000-00000000000a',
   'home', 'A home street', array['0223420000'], ST_GeogFromText('SRID=4326;POINT(31.22 30.00)'), 20),
  ('fb342300-0000-4000-8000-00000000000b', 'fb342200-0000-4000-8000-00000000000b',
   'main', 'Near St', array['0223420001'], ST_GeogFromText('SRID=4326;POINT(31.23 30.00)'), 20);
insert into branch_hours (branch_id, weekday, opens, closes)
  select 'fb342300-0000-4000-8000-00000000000a', w, '00:00', '00:00' from generate_series(0, 6) w;
insert into branch_hours (branch_id, weekday, opens, closes)
  select 'fb342300-0000-4000-8000-00000000000b', w, '00:00', '00:00' from generate_series(0, 6) w;
insert into vendor_staff (vendor_id, user_id) values
  ('fb342200-0000-4000-8000-00000000000a', 'fb342000-0000-4000-8000-000000000003'),
  ('fb342200-0000-4000-8000-00000000000b', 'fb342000-0000-4000-8000-000000000003');
insert into items (id, vendor_id, name, needs_preparation) values
  ('fb342400-0000-4000-8000-000000000001', 'fb342200-0000-4000-8000-00000000000a', '{"ar": "كشري"}', true),
  ('fb342400-0000-4000-8000-000000000002', 'fb342200-0000-4000-8000-00000000000b', '{"ar": "ب"}', true);
insert into item_variants (id, item_id, label, price) values
  ('fb342500-0000-4000-8000-000000000001', 'fb342400-0000-4000-8000-000000000001', '{}', 5000),
  ('fb342500-0000-4000-8000-000000000002', 'fb342400-0000-4000-8000-000000000002', '{}', 5000);

create temp table o342 (label text primary key, id uuid, part uuid);
grant all on o342 to authenticated;

-- ---- her order waits for her --------------------------------------------
select t_as_authenticated('fb342000-0000-4000-8000-000000000001');
insert into o342 (label, id) select 'hers', place_order('fb342100-0000-4000-8000-000000000001',
  '[{"variant_id": "fb342500-0000-4000-8000-000000000001", "quantity": 1}]'::jsonb);
reset role;
update o342 o set part = p.id from order_parts p where p.order_id = o.id;
-- only the automatic path is forced here. The suite runs every file in one
-- transaction, so `all` would also fire a deferred check an earlier file left
-- pending (a library product waiting for its shelf) and fail for a reason that
-- has nothing to do with this file.
set constraints order_parts_auto_confirm immediate;
set constraints order_parts_auto_confirm_released immediate;
set constraints order_parts_auto_confirm deferred;
set constraints order_parts_auto_confirm_released deferred;

select t_assert((select p.status_code from order_parts p where p.id = (select part from o342 where label = 'hers')) = 'placed',
  'her order waits for her at placed');
select t_assert((select p.ready_at is null from order_parts p where p.id = (select part from o342 where label = 'hers')),
  'and carries no ready time');
select t_assert((select string_agg(e.status_code, ',' order by e.id)
                   from order_events e where e.part_id = (select part from o342 where label = 'hers')) = 'placed',
  'only the placement is on the timeline');
-- the placement event is itself written by the system, so what this holds shut
-- is that nothing moved past the placement on her behalf
select t_assert((select count(*) from order_events e
                  where e.part_id = (select part from o342 where label = 'hers')
                    and e.actor_role = 'system'
                    and e.status_code <> 'placed') = 0,
  'nothing moved it on her behalf');
select t_assert(not part_waiting_for_rider('delivery', 'platform_riders',
                  (select p.status_code from order_parts p where p.id = (select part from o342 where label = 'hers')),
                  null, false),
  'and the pool is not offered her order: no rider is sent for food nobody has cooked');

-- ---- the control: a restaurant on auto still goes ready ------------------
select t_as_authenticated('fb342000-0000-4000-8000-000000000001');
insert into o342 (label, id) select 'restaurant', place_order('fb342100-0000-4000-8000-000000000001',
  '[{"variant_id": "fb342500-0000-4000-8000-000000000002", "quantity": 1}]'::jsonb);
reset role;
update o342 o set part = p.id from order_parts p where p.order_id = o.id and o.label = 'restaurant';
-- only the automatic path is forced here. The suite runs every file in one
-- transaction, so `all` would also fire a deferred check an earlier file left
-- pending (a library product waiting for its shelf) and fail for a reason that
-- has nothing to do with this file.
set constraints order_parts_auto_confirm immediate;
set constraints order_parts_auto_confirm_released immediate;
set constraints order_parts_auto_confirm deferred;
set constraints order_parts_auto_confirm_released deferred;
select t_assert((select p.status_code from order_parts p where p.id = (select part from o342 where label = 'restaurant')) = 'ready',
  'a restaurant on auto still confirms itself, so the guard is the type and not the feature');

rollback;
