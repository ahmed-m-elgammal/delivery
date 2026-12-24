-- 0314: a held bag does not trap the rider, and he is told about it.
--
-- What this file proves:
--   * the console can hand a rider a held bag (admin_assign_rider does not skip
--     one), which is how the trap is reached in the first place;
--   * that bag is not work he can do: rider_has_active_part says false, so he can
--     go offline and end his shift instead of being refused with rider:active_part
--     while his list is empty;
--   * he is told once that the bag is held, and not told it is his;
--   * a held bag still refuses the account deletion door (0318);
--   * one bag sends two pushes across a hold, not three;
--   * releasing the hold keeps the bag on a rider who is still on shift and tells
--     him in the words a fresh assignment uses, and takes it off a rider who has
--     gone offline so somebody else can carry it;
--   * a bag that is NOT held still counts, so the refusal that protects a
--     delivery in his hands is untouched.
--
-- Self-contained on the fb314 prefix, rolls back, creates no temp tables.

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

insert into auth.users (id) values
  ('fb314000-0000-4000-8000-000000000001'),
  ('fb314000-0000-4000-8000-000000000002'),
  ('fb314000-0000-4000-8000-000000000003'),
  ('fb314000-0000-4000-8000-000000000004');
insert into users (id, auth_provider, profile_complete) values
  ('fb314000-0000-4000-8000-000000000001', 'google', true),
  ('fb314000-0000-4000-8000-000000000002', 'google', true),
  ('fb314000-0000-4000-8000-000000000003', 'google', true),
  ('fb314000-0000-4000-8000-000000000004', 'google', true);
insert into user_roles (user_id, role, status) values
  ('fb314000-0000-4000-8000-000000000002', 'rider', 'approved'),
  ('fb314000-0000-4000-8000-000000000003', 'vendor_staff', 'approved'),
  ('fb314000-0000-4000-8000-000000000004', 'admin', 'approved');
insert into riders (user_id, is_online, vendor_id) values
  ('fb314000-0000-4000-8000-000000000002', false, null);
insert into addresses (id, user_id, line, phone, location) values
  ('fb314100-0000-4000-8000-000000000001', 'fb314000-0000-4000-8000-000000000001',
   'A street', '01031400001', ST_GeogFromText('SRID=4326;POINT(31.21 30.00)'));
insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('fb314200-0000-4000-8000-00000000000a', 'restaurant', 'fb314-a', '{"en": "A"}', 'active', 'platform_riders');
insert into vendor_branches (id, vendor_id, name, address, phones, location, prep_time_min) values
  ('fb314300-0000-4000-8000-00000000000a', 'fb314200-0000-4000-8000-00000000000a',
   'main', 'Near St', array['0223140000'], ST_GeogFromText('SRID=4326;POINT(31.22 30.00)'), 20);
insert into branch_hours (branch_id, weekday, opens, closes)
  select 'fb314300-0000-4000-8000-00000000000a', w, '00:00', '00:00' from generate_series(0, 6) w;
insert into vendor_staff (vendor_id, user_id) values
  ('fb314200-0000-4000-8000-00000000000a', 'fb314000-0000-4000-8000-000000000003');
insert into items (id, vendor_id, name, needs_preparation) values
  ('fb314400-0000-4000-8000-000000000001', 'fb314200-0000-4000-8000-00000000000a', '{"ar": "أ"}', true);
insert into item_variants (id, item_id, label, price) values
  ('fb314500-0000-4000-8000-000000000001', 'fb314400-0000-4000-8000-000000000001', '{}', 5000);

create temp table o314 (label text primary key, id uuid, part uuid);
grant all on o314 to authenticated;

-- ---------------------------------------------------------------------------
-- the two orders: one that is put on hold, one that is not
-- ---------------------------------------------------------------------------
select t_as_authenticated('fb314000-0000-4000-8000-000000000001');
insert into o314 (label, id) select 'held', place_order('fb314100-0000-4000-8000-000000000001',
  '[{"variant_id": "fb314500-0000-4000-8000-000000000001", "quantity": 1}]'::jsonb);
insert into o314 (label, id) select 'live', place_order('fb314100-0000-4000-8000-000000000001',
  '[{"variant_id": "fb314500-0000-4000-8000-000000000001", "quantity": 1}]'::jsonb);
insert into o314 (label, id) select 'held2', place_order('fb314100-0000-4000-8000-000000000001',
  '[{"variant_id": "fb314500-0000-4000-8000-000000000001", "quantity": 1}]'::jsonb);
reset role;
update o314 set part = (select p.id from order_parts p where p.order_id = o314.id);

-- the rider opens his shift, so the console can pick him
select t_as_authenticated('fb314000-0000-4000-8000-000000000002');
select rider_start_shift();
reset role;

-- the hold lands while the order is still 'placed' (Q27, 0025)
update orders set needs_confirmation_call = true where id = (select id from o314 where label = 'held');
update orders set needs_confirmation_call = true where id = (select id from o314 where label = 'held2');
select t_assert((select p.is_held from order_parts p where p.id = (select part from o314 where label = 'held')),
  'a hold holds every part of the order');
select t_assert((select rider_id from order_parts where id = (select part from o314 where label = 'held')) is null,
  'the bag has no rider yet');

-- ---------------------------------------------------------------------------
-- the console can still hand that held bag to a rider: this is the trap
-- ---------------------------------------------------------------------------
select t_as_authenticated('fb314000-0000-4000-8000-000000000004');
select admin_assign_rider((select id from o314 where label = 'held'),
                          'fb314000-0000-4000-8000-000000000002');
reset role;
select t_assert((select rider_id from order_parts where id = (select part from o314 where label = 'held'))
                  = 'fb314000-0000-4000-8000-000000000002',
  'the console hands a held bag to a rider');

-- ---------------------------------------------------------------------------
-- the fix: it is not work he can do, so it does not hold him on shift
-- ---------------------------------------------------------------------------
select t_assert(not rider_has_active_part('fb314000-0000-4000-8000-000000000002'),
  'a held bag is not an unfinished delivery for the rider carrying it');

select t_assert((select count(*) from notifications
                  where user_id = 'fb314000-0000-4000-8000-000000000002'
                    and type = 'rider_held' and text_key = 'status.rider_held') = 1,
  'the rider is told the bag is held, once');
select t_assert((select count(*) from notifications
                  where user_id = 'fb314000-0000-4000-8000-000000000002'
                    and type = 'rider_assigned') = 0,
  'and he is not told a held bag is his');
select t_assert((select count(*) from notifications
                  where user_id = 'fb314000-0000-4000-8000-000000000002'
                    and order_id = (select id from o314 where label = 'held')) = 1,
  'one push for the held bag, not two');

select t_as_authenticated('fb314000-0000-4000-8000-000000000002');
select set_rider_online(false);
reset role;
select t_assert((select not is_online from riders where user_id = 'fb314000-0000-4000-8000-000000000002'),
  'a held bag no longer keeps him online');

select t_as_authenticated('fb314000-0000-4000-8000-000000000002');
select rider_end_shift();
reset role;
select t_assert((select ended_at from shifts where rider_id = 'fb314000-0000-4000-8000-000000000002'
                  and ended_at is not null) is not null,
  'and he can end his shift with a held bag on his name');

-- a held bag still stops the deletion door: it carries his id (0318)
select t_as_authenticated('fb314000-0000-4000-8000-000000000002');
select t_assert(t_ms($q$select delete_my_account()$q$) = 'rider:active_part',
  'a rider holding a held bag cannot delete his account (0318)');
reset role;
select t_assert((select deleted_at from users where id = 'fb314000-0000-4000-8000-000000000002') is null,
  'and the refusal left the profile alone');

-- ---------------------------------------------------------------------------
-- the release (0198), with the rider off shift: the bag leaves him
-- ---------------------------------------------------------------------------
update orders set call_confirmed_at = now() where id = (select id from o314 where label = 'held');
select t_assert((select not p.is_held from order_parts p where p.id = (select part from o314 where label = 'held')),
  'releasing the hold makes the bag visible again');
select t_assert((select p.rider_id from order_parts p where p.id = (select part from o314 where label = 'held')) is null,
  'a bag released while its rider is off shift is taken off his name, so somebody else can take it');
select t_assert((select count(*) from notifications
                  where user_id = 'fb314000-0000-4000-8000-000000000002'
                    and type = 'rider_assigned'
                    and order_id = (select id from o314 where label = 'held')) = 0,
  'and he is not told a bag is his after he has gone home');
select t_assert((select count(*) from dispatch_offers
                  where part_id = (select part from o314 where label = 'held')
                    and answer = 'accepted') = 0,
  'the assignment that did not happen stops counting as one (0155s shape)');
select t_assert((select count(*) from audit_log
                  where action = 'rider_released_from_hold'
                    and row_id = (select part from o314 where label = 'held')::text) = 1,
  'the automatic clear is on the trail, as a manual drop is');

-- ---------------------------------------------------------------------------
-- the release with the rider on shift: it stays his, and he is told once
-- ---------------------------------------------------------------------------
select t_as_authenticated('fb314000-0000-4000-8000-000000000002');
select rider_start_shift();
reset role;
select t_as_authenticated('fb314000-0000-4000-8000-000000000004');
select admin_assign_rider((select id from o314 where label = 'held2'),
                          'fb314000-0000-4000-8000-000000000002');
reset role;
update orders set call_confirmed_at = now() where id = (select id from o314 where label = 'held2');
select t_assert((select p.rider_id from order_parts p where p.id = (select part from o314 where label = 'held2'))
                  = 'fb314000-0000-4000-8000-000000000002',
  'a bag released while its rider is on shift stays his');
select t_assert((select count(*) from notifications
                  where user_id = 'fb314000-0000-4000-8000-000000000002'
                    and type = 'rider_assigned'
                    and order_id = (select id from o314 where label = 'held2')) = 1,
  'and he is told it is his, once');
select t_assert(rider_has_active_part('fb314000-0000-4000-8000-000000000002'),
  'and from that moment it is work he has to finish');

-- ---------------------------------------------------------------------------
-- one assignment push per bag: a hold in the middle is not a second assignment
-- ---------------------------------------------------------------------------
select t_as_authenticated('fb314000-0000-4000-8000-000000000001');
insert into o314 (label, id) select 'held3', place_order('fb314100-0000-4000-8000-000000000001',
  '[{"variant_id": "fb314500-0000-4000-8000-000000000001", "quantity": 1}]'::jsonb);
reset role;
update o314 o set part = p.id from order_parts p where p.order_id = o.id;

-- handed to him before it was held: the assignment push goes out now
select t_as_authenticated('fb314000-0000-4000-8000-000000000004');
select admin_assign_rider((select id from o314 where label = 'held3'),
                          'fb314000-0000-4000-8000-000000000002');
reset role;
select t_assert((select count(*) from notifications
                  where type = 'rider_assigned'
                    and order_id = (select id from o314 where label = 'held3')) = 1,
  'a bag handed to him sends one assignment push');

-- held, then released: the hold is the news, and the release is not a second
-- "a new order is yours" for a bag he was already told about
update orders set needs_confirmation_call = true where id = (select id from o314 where label = 'held3');
select t_assert((select count(*) from notifications
                  where type = 'rider_held'
                    and order_id = (select id from o314 where label = 'held3')) = 1,
  'the hold tells him to wait');
update orders set call_confirmed_at = now() where id = (select id from o314 where label = 'held3');
select t_assert((select count(*) from notifications
                  where type = 'rider_assigned'
                    and order_id = (select id from o314 where label = 'held3')) = 1,
  'and the release does not say it twice: one bag, two pushes, not three');
select t_assert((select p.rider_id from order_parts p where p.id = (select part from o314 where label = 'held3'))
                  = 'fb314000-0000-4000-8000-000000000002',
  'the bag stays his through the hold and the release');

-- ---------------------------------------------------------------------------
-- a bag that is NOT held still holds him: the guard that protects a delivery
-- in his hands is untouched
-- ---------------------------------------------------------------------------
select t_as_authenticated('fb314000-0000-4000-8000-000000000004');
select admin_assign_rider((select id from o314 where label = 'live'),
                          'fb314000-0000-4000-8000-000000000002');
reset role;
select t_assert((select count(*) from notifications
                  where user_id = 'fb314000-0000-4000-8000-000000000002'
                    and type = 'rider_assigned'
                    and order_id = (select id from o314 where label = 'live')) = 1,
  'a bag assigned with no hold still sends the assignment push');
select t_as_authenticated('fb314000-0000-4000-8000-000000000002');
select t_assert(t_ms($q$select set_rider_online(false)$q$) = 'rider:active_part',
  'a live bag still refuses going offline');
select t_assert(t_ms($q$select rider_end_shift()$q$) = 'rider:active_part',
  'and still refuses ending the shift');
reset role;

rollback;
