-- 0201: the admin can find the orders waiting on a confirmation call.
--
-- The held read is what the dashboard figure opens: it must list exactly the
-- orders that are held, newest first, and drop one the moment it is released
-- through admin_confirm_order - the real writer, not a fixture. "Held" is
-- needs_confirmation_call with no call_confirmed_at (0202 keeps those two in
-- step), so a released order cannot linger in the list with a release button
-- that has nothing left to do.
--
-- Self-contained: ids use the fe21 prefix, and it rolls back.

reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) values
  ('fe210000-0000-4000-8000-000000000001'),
  ('fe210000-0000-4000-8000-000000000002');
insert into users (id, auth_provider, profile_complete, display_name) values
  ('fe210000-0000-4000-8000-000000000001', 'google', true, 'Admin 201'),
  ('fe210000-0000-4000-8000-000000000002', 'google', true, 'Customer 201');
insert into user_roles (user_id, role, status) values
  ('fe210000-0000-4000-8000-000000000001', 'admin', 'approved');
insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('fe211000-0000-4000-8000-00000000000a', 'restaurant', 'ah201-a', '{"en": "A"}', 'active', 'platform_riders');

-- one held order and one ordinary order, so the read has something to leave out
insert into orders (id, customer_id, address_line, address_phone, needs_confirmation_call) values
  ('fe213000-0000-4000-8000-000000000001', 'fe210000-0000-4000-8000-000000000002', 'St', '01099999001', true),
  ('fe213000-0000-4000-8000-000000000002', 'fe210000-0000-4000-8000-000000000002', 'St', '01099999002', false);
insert into order_parts (id, order_id, vendor_id, delivery_mode, flow_code, items_total,
                         commission_pct, prep_time_min, needs_preparation) values
  ('fe214000-0000-4000-8000-000000000001', 'fe213000-0000-4000-8000-000000000001',
   'fe211000-0000-4000-8000-00000000000a', 'platform_riders', 'delivery_platform', 4000, 20, 20, true),
  ('fe214000-0000-4000-8000-000000000002', 'fe213000-0000-4000-8000-000000000002',
   'fe211000-0000-4000-8000-00000000000a', 'platform_riders', 'delivery_platform', 4000, 20, 20, true);

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fe210000-0000-4000-8000-000000000001"}', false);

-- the held order is listed, the ordinary one is not, and the count the figure
-- shows is the number of rows the list opens
create temp table fe21_held as
  select admin_held_orders() as body;
grant select on fe21_held to authenticated;

select t_assert(exists (select 1 from jsonb_array_elements((select body from fe21_held) -> 'rows') r
                         where r ->> 'id' = 'fe213000-0000-4000-8000-000000000001'),
  'the held order is in the list');
select t_assert(not exists (select 1 from jsonb_array_elements((select body from fe21_held) -> 'rows') r
                             where r ->> 'id' = 'fe213000-0000-4000-8000-000000000002'),
  'an order that is not held is not in it');
select t_assert(((select body from fe21_held) ->> 'total')::int
                = jsonb_array_length((select body from fe21_held) -> 'rows'),
  'the figure the dashboard shows is the number of rows the list opens');
select t_assert(((select body from fe21_held) -> 'rows' -> 0 ->> 'needsConfirmationCall')::boolean,
  'and the card it opens knows the order is waiting on a call');

-- the release is the real writer: once it runs, the order leaves the list
select admin_confirm_order('fe213000-0000-4000-8000-000000000001', 'called, confirmed');
create temp table fe21_after as
  select admin_held_orders() as body;
grant select on fe21_after to authenticated;
reset role;

select t_assert(not exists (select 1 from jsonb_array_elements((select body from fe21_after) -> 'rows') r
                             where r ->> 'id' = 'fe213000-0000-4000-8000-000000000001'),
  'a released order leaves the held list');
-- relative to the baseline the fixture itself read, never an absolute zero: this
-- runs against a shared database, and any other order held by anyone else made an
-- absolute count fail while the list was behaving correctly
select t_assert(((select body from fe21_after) ->> 'total')::int
                = ((select body from fe21_held) ->> 'total')::int - 1,
  'and the figure follows it down by exactly the one order that left the list, so the tile cannot count what the list will not open');

-- a customer cannot read the list at all
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fe210000-0000-4000-8000-000000000002"}', false);
select t_assert(t_ms($q$select admin_held_orders()$q$) = 'admin_orders:not_admin',
  'a customer cannot list held orders');
reset role;

rollback;
