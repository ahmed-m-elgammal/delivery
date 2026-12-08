-- 107: the rider's history read (0148).
--
-- One delivery carried to the end, then the history the app draws for it: the
-- order's code, the status it ended in, the time it ended, and nothing about
-- money. The empty case is the other half: a rider who has finished nothing
-- gets an empty list, not an error and not a row.
--
-- Runs as the authenticated role. Rolls back. Ids use the fe09 prefix.
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

update settings set value = '"flat"' where key = 'delivery_fee_mode';
update settings set value = '2500' where key = 'base_delivery_fee';
update settings set value = '25' where key = 'extra_vendor_fee_pct';
update settings set value = '"additive"' where key = 'fee_formula';
update settings set value = '20' where key = 'commission_pct';
update settings set value = null where key = 'delivery_range_km';
update settings set value = '1' where key = 'rider_max_active_claims';

insert into auth.users (id) values
  ('fe090000-0000-4000-8000-000000000001'), ('fe090000-0000-4000-8000-000000000002'),
  ('fe090000-0000-4000-8000-000000000004');
insert into users (id, auth_provider, profile_complete, display_name, phone, email) values
  ('fe090000-0000-4000-8000-000000000001', 'google', true, 'History Customer', '01090000001', 'h9-cust@test.example'),
  ('fe090000-0000-4000-8000-000000000002', 'google', true, 'History Rider', '01090000002', 'h9-rider@test.example'),
  ('fe090000-0000-4000-8000-000000000004', 'google', true, 'History Vendor', '01090000004', 'h9-v@test.example');
insert into user_roles (user_id, role, status) values
  ('fe090000-0000-4000-8000-000000000002', 'rider', 'approved');
insert into riders (user_id, is_online) values ('fe090000-0000-4000-8000-000000000002', true);

insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('fe091000-0000-4000-8000-00000000000a', 'restaurant', 'h9-a', '{"ar": "أ", "en": "A"}', 'active', 'platform_riders');
insert into vendor_branches (id, vendor_id, name, address, phones, prep_time_min) values
  ('fe092000-0000-4000-8000-00000000000a', 'fe091000-0000-4000-8000-00000000000a',
   'Main', 'Branch A St', array['0222222222'], 10);
insert into branch_hours (branch_id, weekday, opens, closes)
  select b.id, w, '00:00', '00:00' from vendor_branches b
   cross join generate_series(0, 6) w
   where b.id = 'fe092000-0000-4000-8000-00000000000a';
insert into vendor_staff (vendor_id, user_id, staff_role) values
  ('fe091000-0000-4000-8000-00000000000a', 'fe090000-0000-4000-8000-000000000004', 'owner');
insert into items (id, vendor_id, name) values
  ('fe093000-0000-4000-8000-00000000000a', 'fe091000-0000-4000-8000-00000000000a', '{"ar": "كشري", "en": "Koshari"}');
insert into item_variants (id, item_id, label, price) values
  ('fe094000-0000-4000-8000-00000000000a', 'fe093000-0000-4000-8000-00000000000a', '{"en": "Large"}', 10000);
insert into addresses (id, user_id, line, phone, location) values
  ('fe095000-0000-4000-8000-000000000001', 'fe090000-0000-4000-8000-000000000001',
   '12 Nile St', '01090000001', ST_GeogFromText('SRID=4326;POINT(34.8 31.1)'));

-- ===== a rider who has finished nothing =====
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fe090000-0000-4000-8000-000000000002"}', false);
create temp table h_empty as select rider_order_history() as j;
grant all on h_empty to authenticated;
select t_assert((select jsonb_array_length(j -> 'rows') from h_empty) = 0,
  'nothing finished: an empty list, not an error');

-- ===== the customer places an order, the vendor cooks it, the rider delivers =
select set_config('request.jwt.claims', '{"sub":"fe090000-0000-4000-8000-000000000001"}', false);
create temp table o (id uuid);
grant all on o to authenticated;
insert into o select place_order('fe095000-0000-4000-8000-000000000001',
  '[{"variant_id": "fe094000-0000-4000-8000-00000000000a", "quantity": 1}]'::jsonb);

select set_config('request.jwt.claims', '{"sub":"fe090000-0000-4000-8000-000000000004"}', false);
select vendor_order_action((select p.id from order_parts p where p.order_id = (select id from o)), 'accept', 10);
select vendor_order_action((select p.id from order_parts p where p.order_id = (select id from o)), 'ready');

select set_config('request.jwt.claims', '{"sub":"fe090000-0000-4000-8000-000000000002"}', false);
create temp table claim as select rider_claim((select id from o)) as j;
grant all on claim to authenticated;
select rider_order_action((select p.id from order_parts p where p.order_id = (select id from o)), 'picked_up');
select rider_order_action((select p.id from order_parts p where p.order_id = (select id from o)), 'on_the_way');

-- a live delivery is not history yet
create temp table h_live as select rider_order_history() as j;
grant all on h_live to authenticated;
select t_assert((select jsonb_array_length(j -> 'rows') from h_live) = 0,
  'a part still on the way is not in the history');

select rider_order_action((select p.id from order_parts p where p.order_id = (select id from o)), 'delivered');

-- ===== what the history tab draws =====
create temp table h as select rider_order_history() as j;
grant all on h to authenticated;
select t_assert((select jsonb_array_length(j -> 'rows') from h) = 1,
  'the finished delivery is one row');
select t_assert((select (r ->> 'order_code') from h, jsonb_array_elements(j -> 'rows') r)
                 = order_code((select id from o)),
  'the row names the order the rider carried');
select t_assert((select (r ->> 'status_code') from h, jsonb_array_elements(j -> 'rows') r) = 'delivered',
  'and the status it ended in');
select t_assert((select (r ->> 'at') from h, jsonb_array_elements(j -> 'rows') r) is not null,
  'and the time it ended, which is what makes it a record');
select t_assert((select (r ->> 'id')::bigint from h, jsonb_array_elements(j -> 'rows') r) > 0,
  'the row carries the key the cursor pages by');
-- no money in this payload: the money tab is the one that answers that
select t_assert(not exists (
    select 1 from h, jsonb_array_elements(j -> 'rows') r,
         jsonb_object_keys(r) k
     where k in ('amount', 'balance', 'collected', 'earned', 'net')),
  'the history row carries no amount of any kind');

-- ===== the page is keyed, and the cursor walks back =====
select t_assert((select (r ->> 'id')::bigint from h, jsonb_array_elements(j -> 'rows') r)
                 = (select max(id) from order_events
                     where part_id = (select p.id from order_parts p where p.order_id = (select id from o))
                       and status_code = 'delivered'),
  'the key is the event that finished the part');
create temp table h_before as select rider_order_history(20, 1) as j;
grant all on h_before to authenticated;
select t_assert((select jsonb_array_length(j -> 'rows') from h_before) = 0,
  'a cursor below the first key returns nothing rather than the same page again');
reset role;

rollback;
