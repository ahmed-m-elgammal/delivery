-- 0119/0120: a part with nothing to prepare is accepted at placement, and the
-- customer keeps the cancel window on it. Runs as the authenticated role.
-- Rolls back, creates no temp tables. Ids use the fd95 prefix.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;
update settings set value = '"flat"' where key = 'delivery_fee_mode';
update settings set value = '2500' where key = 'base_delivery_fee';
update settings set value = null where key = 'delivery_range_km';
update settings set value = '5' where key = 'cancel_window_min';
update settings set value = 'false' where key = 'multi_vendor_cart_enabled';

insert into auth.users (id) values
  ('fd950000-0000-4000-8000-000000000001'),
  ('fd950000-0000-4000-8000-000000000002'),
  ('fd950000-0000-4000-8000-000000000003');
insert into users (id, auth_provider, profile_complete, is_flagged) values
  ('fd950000-0000-4000-8000-000000000001', 'google', true, false), -- customer
  ('fd950000-0000-4000-8000-000000000002', 'google', true, true),  -- flagged customer
  ('fd950000-0000-4000-8000-000000000003', 'google', true, false); -- vendor staff
insert into user_roles (user_id, role, status) values
  ('fd950000-0000-4000-8000-000000000003', 'vendor_staff', 'approved');
insert into addresses (id, user_id, line, phone, location) values
  ('fd95a000-0000-4000-8000-000000000001', 'fd950000-0000-4000-8000-000000000001',
   'A street', '01000000001', ST_GeogFromText('SRID=4326;POINT(34.8 31.1)')),
  ('fd95a000-0000-4000-8000-000000000002', 'fd950000-0000-4000-8000-000000000002',
   'B street', '01000000002', ST_GeogFromText('SRID=4326;POINT(34.8 31.1)'));
insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('fd95b000-0000-4000-8000-00000000000a', 'market', 'ap95-a', '{"en": "A"}', 'active', 'platform_riders');
insert into vendor_branches (id, vendor_id, name, prep_time_min) values
  ('fd95c000-0000-4000-8000-00000000000a', 'fd95b000-0000-4000-8000-00000000000a', 'main', 20);
insert into branch_hours (branch_id, weekday, opens, closes)
  select 'fd95c000-0000-4000-8000-00000000000a', w, '00:00', '00:00' from generate_series(0, 6) w;
insert into vendor_staff (vendor_id, user_id) values
  ('fd95b000-0000-4000-8000-00000000000a', 'fd950000-0000-4000-8000-000000000003');
-- one dish the kitchen makes, one sealed bottle
insert into items (id, vendor_id, name, needs_preparation) values
  ('fd95d000-0000-4000-8000-000000000001', 'fd95b000-0000-4000-8000-00000000000a', '{"ar": "كشري"}', true),
  ('fd95d000-0000-4000-8000-000000000002', 'fd95b000-0000-4000-8000-00000000000a', '{"ar": "مياه"}', false);
insert into item_variants (id, item_id, label, price) values
  ('fd95e000-0000-4000-8000-000000000001', 'fd95d000-0000-4000-8000-000000000001', '{}', 5000),
  ('fd95e000-0000-4000-8000-000000000002', 'fd95d000-0000-4000-8000-000000000002', '{}', 500);

create or replace function t_po_095(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $f$;
grant execute on function t_po_095(text) to authenticated;

create temp table o95 (label text primary key, id uuid);
grant all on o95 to authenticated;

-- the sealed bottle alone: the system accepts it at placement
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd950000-0000-4000-8000-000000000001"}', false);
insert into o95 select 'sealed', place_order('fd95a000-0000-4000-8000-000000000001',
  '[{"variant_id": "fd95e000-0000-4000-8000-000000000002", "quantity": 1}]'::jsonb);
select t_assert((select status_code from order_parts where order_id = (select id from o95 where label = 'sealed')) = 'accepted',
  'a part with nothing to prepare is accepted at placement');
select t_assert(not (select needs_preparation from order_parts where order_id = (select id from o95 where label = 'sealed')),
  'the part records that nothing needed preparation');
select t_assert((select accepted_at from order_parts where order_id = (select id from o95 where label = 'sealed')) is not null,
  'the acceptance time is set, as the vendor accept would set it');
select t_assert((select array_agg(status_code order by id) from order_events
                  where order_id = (select id from o95 where label = 'sealed'))
                = array['placed', 'accepted'],
  'two events, in order: placed, then accepted');
select t_assert((select actor_role from order_events where order_id = (select id from o95 where label = 'sealed')
                  and status_code = 'accepted') = 'system'
  and (select actor_id from order_events where order_id = (select id from o95 where label = 'sealed')
        and status_code = 'accepted') is null,
  'the acceptance names the system and no person');

-- the dish: the vendor still accepts it, exactly as before
insert into o95 select 'cooked', place_order('fd95a000-0000-4000-8000-000000000001',
  '[{"variant_id": "fd95e000-0000-4000-8000-000000000001", "quantity": 1}]'::jsonb);
select t_assert((select status_code from order_parts where order_id = (select id from o95 where label = 'cooked')) = 'placed',
  'a part that needs preparation still waits for the vendor');
select t_assert((select needs_preparation from order_parts where order_id = (select id from o95 where label = 'cooked')),
  'the part records that it needs preparation');
select t_assert((select count(*) from order_events where order_id = (select id from o95 where label = 'cooked')) = 1,
  'one event only: placed');

-- Q49: one product that needs preparation makes the whole part wait
insert into o95 select 'mixed', place_order('fd95a000-0000-4000-8000-000000000001',
  '[{"variant_id": "fd95e000-0000-4000-8000-000000000001", "quantity": 1},
    {"variant_id": "fd95e000-0000-4000-8000-000000000002", "quantity": 2}]'::jsonb);
select t_assert((select status_code from order_parts where order_id = (select id from o95 where label = 'mixed')) = 'placed',
  'a part with one product that needs preparation waits (Q49)');
reset role;

-- Q27: a flagged customer's order waits for the admin, whatever it holds
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd950000-0000-4000-8000-000000000002"}', false);
insert into o95 select 'held', place_order('fd95a000-0000-4000-8000-000000000002',
  '[{"variant_id": "fd95e000-0000-4000-8000-000000000002", "quantity": 1}]'::jsonb);
select t_assert((select status_code from order_parts where order_id = (select id from o95 where label = 'held')) = 'placed'
  and (select is_held from order_parts where order_id = (select id from o95 where label = 'held')),
  'a held order is not auto-accepted');
select t_assert((select count(*) from order_events where order_id = (select id from o95 where label = 'held')) = 1,
  'a held order writes no acceptance');
reset role;

-- 0120: the customer can still cancel a part the system accepted
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd950000-0000-4000-8000-000000000001"}', false);
select t_assert(t_po_095($q$select cancel_order((select id from o95 where label = 'sealed'))$q$) = 'ok',
  'the 5 minute window still applies to a part the system accepted (Q35)');
select t_assert((select status_code from order_parts where order_id = (select id from o95 where label = 'sealed')) = 'cancelled',
  'the part is cancelled');
select t_assert(t_po_095($q$select cancel_order((select id from o95 where label = 'cooked'))$q$) = 'ok',
  'an order nobody accepted still cancels');
-- a vendor moving the part on closes the window, as it always did
select t_assert((select status_code from order_parts where order_id = (select id from o95 where label = 'mixed')) = 'placed',
  'the mixed part is still placed');
reset role;
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd950000-0000-4000-8000-000000000003"}', false);
select vendor_order_action((select p.id from order_parts p where p.order_id = (select id from o95 where label = 'mixed')),
  'accept');
reset role;
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd950000-0000-4000-8000-000000000001"}', false);
select t_assert(t_po_095($q$select cancel_order((select id from o95 where label = 'mixed'))$q$)
  = 'cancel_order:vendor_accepted',
  'a vendor acceptance still closes the window');

-- and the window itself still closes: push the deadline into the past. As the
-- owner, not as a customer: RLS hides another customer's rows and the update
-- would quietly touch nothing.
reset role;
update order_parts set cancellable_until = now() - interval '1 minute'
 where order_id = (select id from o95 where label = 'held');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd950000-0000-4000-8000-000000000002"}', false);
select t_assert(t_po_095($q$select cancel_order((select id from o95 where label = 'held'))$q$)
  = 'cancel_order:window_closed', 'the window still ends by the clock');
reset role;

-- the step itself now names the system, which is what lets the event through
select t_assert((select 'system' = any (set_by_roles) from status_steps
                  where flow_code = 'delivery_platform' and code = 'accepted'),
  'the system may set accepted');
select t_assert(not (select 'system' = any (set_by_roles) from status_steps
                      where flow_code = 'delivery_platform' and code = 'delivered'),
  'and nothing else moved: a rider step still names only riders');
-- the settings this file changes go back to the shipped values: the suite
-- is one transaction, so a value left behind is a value the next file reads
reset role;
select set_config('request.jwt.claims', '', true);
update settings set value = 'true'::jsonb where key = 'multi_vendor_cart_enabled';
rollback;
