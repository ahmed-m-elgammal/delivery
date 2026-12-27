-- 0319: a cancel at a shop on auto, and the rider paid for the trip when he had
-- already claimed the bag.
--
-- Three cases, the ones Ali asked for:
--   1. cancel straight away, no rider: allowed, and no money moves;
--   2. cancel straight away with a rider already on the bag: allowed, and he is
--      paid the trip, with the platform bearing the fee, the customer carrying
--      nothing, and the shop bearing nothing;
--   3. cancel with the automatic confirmation already fired: still allowed.
--
-- The third case is what this file has always protected, and the name used to
-- say "window" because the window was the other thing that closed a cancel.
-- 0363 retires the window and keeps the auto rule, so the case is now stated as
-- it is: a shop on auto_confirm has not taken the order, and only a person's
-- acceptance does.
--
-- Self-contained on the fb319 prefix, rolls back, creates no temp tables.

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
  ('fb319000-0000-4000-8000-000000000001'),
  ('fb319000-0000-4000-8000-000000000002'),
  ('fb319000-0000-4000-8000-000000000003'),
  ('fb319000-0000-4000-8000-000000000004'),
  ('fb319000-0000-4000-8000-000000000005');
insert into users (id, auth_provider, profile_complete) values
  ('fb319000-0000-4000-8000-000000000001', 'google', true),
  ('fb319000-0000-4000-8000-000000000002', 'google', true),
  ('fb319000-0000-4000-8000-000000000003', 'google', true),
  ('fb319000-0000-4000-8000-000000000004', 'google', true),
  ('fb319000-0000-4000-8000-000000000005', 'google', true);
insert into user_roles (user_id, role, status) values
  ('fb319000-0000-4000-8000-000000000002', 'rider', 'approved'),
  ('fb319000-0000-4000-8000-000000000003', 'vendor_staff', 'approved'),
  ('fb319000-0000-4000-8000-000000000004', 'admin', 'approved');
insert into riders (user_id, is_online, vendor_id) values
  ('fb319000-0000-4000-8000-000000000002', true, null);
insert into addresses (id, user_id, line, phone, location) values
  ('fb319100-0000-4000-8000-000000000001', 'fb319000-0000-4000-8000-000000000001',
   'A street', '01031900001', ST_GeogFromText('SRID=4326;POINT(31.21 30.00)')),
  ('fb319100-0000-4000-8000-000000000002', 'fb319000-0000-4000-8000-000000000005',
   'B street', '01031900005', ST_GeogFromText('SRID=4326;POINT(31.21 30.00)'));
insert into vendors (id, type_code, slug, name, status, delivery_mode, auto_confirm) values
  ('fb319200-0000-4000-8000-00000000000a', 'restaurant', 'fb319-a', '{"en": "A"}', 'active', 'platform_riders', true);
insert into vendor_branches (id, vendor_id, name, address, phones, location, prep_time_min) values
  ('fb319300-0000-4000-8000-00000000000a', 'fb319200-0000-4000-8000-00000000000a',
   'main', 'Near St', array['0223190000'], ST_GeogFromText('SRID=4326;POINT(31.22 30.00)'), 20);
insert into branch_hours (branch_id, weekday, opens, closes)
  select 'fb319300-0000-4000-8000-00000000000a', w, '00:00', '00:00' from generate_series(0, 6) w;
insert into vendor_staff (vendor_id, user_id) values
  ('fb319200-0000-4000-8000-00000000000a', 'fb319000-0000-4000-8000-000000000003');
insert into items (id, vendor_id, name, needs_preparation) values
  ('fb319400-0000-4000-8000-000000000001', 'fb319200-0000-4000-8000-00000000000a', '{"ar": "أ"}', true);
insert into item_variants (id, item_id, label, price) values
  ('fb319500-0000-4000-8000-000000000001', 'fb319400-0000-4000-8000-000000000001', '{}', 5000);

create temp table o319 (label text primary key, id uuid, part uuid);
grant all on o319 to authenticated;

-- ---------------------------------------------------------------------------
-- 1. ten seconds in, nobody has the bag
-- ---------------------------------------------------------------------------
select t_as_authenticated('fb319000-0000-4000-8000-000000000001');
insert into o319 (label, id) select 'alone', place_order('fb319100-0000-4000-8000-000000000001',
  '[{"variant_id": "fb319500-0000-4000-8000-000000000001", "quantity": 1}]'::jsonb);
reset role;
update o319 o set part = p.id from order_parts p where p.order_id = o.id;
-- the automatic confirmation is deferred: fire it now, the way a commit would
set constraints all immediate;
set constraints all deferred;
select t_assert((select p.status_code from order_parts p where p.id = (select part from o319 where label = 'alone')) = 'ready',
  'the shop is on auto, so the bag is ready at once');

select t_as_authenticated('fb319000-0000-4000-8000-000000000001');
select cancel_order((select id from o319 where label = 'alone'), 'changed my mind');
reset role;
select t_assert((select p.status_code from order_parts p where p.id = (select part from o319 where label = 'alone')) = 'cancelled',
  'a ready bag at a shop on auto is still cancellable inside the window');
select t_assert((select count(*) from ledger_entries
                  where order_id = (select id from o319 where label = 'alone')) = 0,
  'and nobody is charged or paid when no rider had it');

-- ---------------------------------------------------------------------------
-- 2. ten seconds in, a rider has already claimed it
-- ---------------------------------------------------------------------------
select t_as_authenticated('fb319000-0000-4000-8000-000000000001');
insert into o319 (label, id) select 'claimed', place_order('fb319100-0000-4000-8000-000000000001',
  '[{"variant_id": "fb319500-0000-4000-8000-000000000001", "quantity": 1}]'::jsonb);
reset role;
update o319 o set part = p.id from order_parts p where p.order_id = o.id;
-- the automatic confirmation is deferred: fire it now, the way a commit would
set constraints all immediate;
set constraints all deferred;

select t_as_authenticated('fb319000-0000-4000-8000-000000000004');
select admin_assign_rider((select id from o319 where label = 'claimed'),
                          'fb319000-0000-4000-8000-000000000002');
reset role;
select t_assert((select p.rider_id from order_parts p where p.id = (select part from o319 where label = 'claimed'))
                  = 'fb319000-0000-4000-8000-000000000002',
  'a rider is on the bag');

select t_as_authenticated('fb319000-0000-4000-8000-000000000001');
select cancel_order((select id from o319 where label = 'claimed'), 'changed my mind');
reset role;
select t_assert((select p.status_code from order_parts p where p.id = (select part from o319 where label = 'claimed')) = 'cancelled',
  'the customer can still cancel inside the window with a rider on the bag');
select t_assert((select count(*) from ledger_entries
                  where order_id = (select id from o319 where label = 'claimed')
                    and entry_type = 'rider_earning'
                    and account_id = 'fb319000-0000-4000-8000-000000000002') = 1,
  'and the rider is paid the trip once, through the refusal writer');
select t_assert((select amount from ledger_entries
                  where order_id = (select id from o319 where label = 'claimed')
                    and entry_type = 'rider_earning') < 0,
  'the earning is his, in the ledger''s sign');
select t_assert((select amount from ledger_entries
                  where order_id = (select id from o319 where label = 'claimed')
                    and entry_type = 'refusal_fee' and account_type = 'platform') =
                -(select delivery_fee_total from orders where id = (select id from o319 where label = 'claimed')),
  'the platform bears the delivery fee as a cost, booked negative as 0213 books one');
select t_assert((select count(*) from ledger_entries
                  where order_id = (select id from o319 where label = 'claimed')
                    and account_type = 'customer') = 0,
  'and the customer carries no debt at all for it');
select t_as_authenticated('fb319000-0000-4000-8000-000000000001');
insert into o319 (label, id) select 'reorder', place_order('fb319100-0000-4000-8000-000000000001',
  '[{"variant_id": "fb319500-0000-4000-8000-000000000001", "quantity": 1}]'::jsonb);
reset role;
update o319 o set part = p.id from order_parts p where p.order_id = o.id;
set constraints all immediate;
set constraints all deferred;
select t_assert((select count(*) from orders where id = (select id from o319 where label = 'reorder')) = 1,
  'and he can order again straight away: no outstanding_debt');
select t_assert((select count(*) from ledger_entries
                  where order_id = (select id from o319 where label = 'claimed')
                    and entry_type in ('refusal_food_due', 'vendor_food_due')) = 0,
  'and the shop is paid nothing for food it never cooked');
select t_assert(not rider_has_active_part('fb319000-0000-4000-8000-000000000002'),
  'the rider is free again, and not holding a dead bag');

-- ---------------------------------------------------------------------------
-- 3. the automatic confirmation has fired and the part sits at ready. A second
-- customer, so this case cannot lean on anything the first one did.
-- ---------------------------------------------------------------------------
select t_as_authenticated('fb319000-0000-4000-8000-000000000005');
insert into o319 (label, id) select 'auto', place_order('fb319100-0000-4000-8000-000000000002',
  '[{"variant_id": "fb319500-0000-4000-8000-000000000001", "quantity": 1}]'::jsonb);
reset role;
update o319 o set part = p.id from order_parts p where p.order_id = o.id;
-- the automatic confirmation is deferred: fire it now, the way a commit would
set constraints all immediate;
set constraints all deferred;
select t_assert((select p.status_code from order_parts p where p.id = (select part from o319 where label = 'auto')) = 'ready',
  'the shop on auto has already accepted and marked it ready, both by the system');

select t_as_authenticated('fb319000-0000-4000-8000-000000000005');
select t_assert(t_ms($q$select cancel_order((select id from o319 where label = 'auto'), 'changed my mind')$q$)
  = 'ok',
  'a shop on auto has not taken the order, so the customer can still cancel (0363)');
reset role;
select t_assert((select p.status_code from order_parts p where p.id = (select part from o319 where label = 'auto')) = 'cancelled',
  'and the order is cancelled');

rollback;
