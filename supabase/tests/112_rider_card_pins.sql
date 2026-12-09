-- 0154: the pins reach the rider who holds the bag, and nobody else.
--
-- Six cases:
--   1. the rider holding the part reads both stops: the branch pin from
--      vendor_branches.location and the customer's pin from
--      orders.address_location, as decimal degrees.
--   2. another approved rider gets no card at all for that part, so no pin.
--   3. an account that is not a rider gets no card at all either.
--   4. the pool carries no pin: it is the card every online rider reads, and
--      the customer's address is not in it, in any shape.
--   5. a delivered part still has a card (rider_id stays) and the customer pin
--      is gone with it; the branch pin, which is not a secret, stays.
--   6. an order with no pin and a branch with no location send null, not zeros.
-- Self-contained: ids use the fb12 prefix, and it rolls back.
--
-- The temp tables carry the 154 in their names because the suite runs every
-- file in one session and a temp table outlives the rollback: 0101 already has
-- a c_a, and a plain c_a here collided with it (run 48266171912).
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

-- 1 customer, 2 rider A (holds), 3 rider B (approved and online, holds nothing)
insert into auth.users (id) values
  ('fb120000-0000-4000-8000-000000000001'), ('fb120000-0000-4000-8000-000000000002'),
  ('fb120000-0000-4000-8000-000000000003');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fb120000-0000-4000-8000-000000000001', 'google', true, 'Customer 154', '01000001541'),
  ('fb120000-0000-4000-8000-000000000002', 'google', true, 'Rider A 154', '01000001542'),
  ('fb120000-0000-4000-8000-000000000003', 'google', true, 'Rider B 154', '01000001543');
insert into user_roles (user_id, role, status) values
  ('fb120000-0000-4000-8000-000000000002', 'rider', 'approved'),
  ('fb120000-0000-4000-8000-000000000003', 'rider', 'approved');
insert into riders (user_id, is_online, vendor_id) values
  ('fb120000-0000-4000-8000-000000000002', true, null),
  ('fb120000-0000-4000-8000-000000000003', true, null);
insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('fb12b000-0000-4000-8000-00000000000a', 'restaurant', 'pin-154-a',
   '{"ar": "أ", "en": "Vendor A"}', 'active', 'platform_riders');
-- one branch with a pin (31.25 east, 30.04 north), one without a location
insert into vendor_branches (id, vendor_id, name, address, phones, location) values
  ('fb12c000-0000-4000-8000-00000000000a', 'fb12b000-0000-4000-8000-00000000000a',
   'Main', '9 Road 233', array['0222222222'],
   st_setsrid(st_makepoint(31.2500, 30.0400), 4326)::geography),
  ('fb12c000-0000-4000-8000-00000000000b', 'fb12b000-0000-4000-8000-00000000000a',
   'No Pin', '11 Road 233', array['0222222223'], null);

-- order 1: the customer's pin (31.30 east, 30.05 north), carried by rider A
-- order 2: ready and free, so rider B's pool carries it
-- order 3: no customer pin at all, carried by rider A from the branch with none
insert into orders (id, customer_id, address_line, address_phone, address_location,
                    items_total, delivery_fee_total, delivery_discount, total_payable) values
  ('fb12d000-0000-4000-8000-000000000001', 'fb120000-0000-4000-8000-000000000001',
   '12 Nile St', '01099999991',
   st_setsrid(st_makepoint(31.3000, 30.0500), 4326)::geography, 10000, 2000, 0, 12000),
  ('fb12d000-0000-4000-8000-000000000002', 'fb120000-0000-4000-8000-000000000001',
   '13 Nile St', '01099999992',
   st_setsrid(st_makepoint(31.3100, 30.0600), 4326)::geography, 5000, 2000, 0, 7000),
  ('fb12d000-0000-4000-8000-000000000003', 'fb120000-0000-4000-8000-000000000001',
   '14 Nile St', '01099999993', null, 4000, 2000, 0, 6000);
insert into order_parts (id, order_id, vendor_id, branch_id, flow_code, delivery_mode,
                         status_code, items_total, vendor_discount, promo_discount,
                         rider_id, ready_at, is_held, commission_pct, needs_preparation) values
  ('fb12e000-0000-4000-8000-000000000001', 'fb12d000-0000-4000-8000-000000000001',
   'fb12b000-0000-4000-8000-00000000000a', 'fb12c000-0000-4000-8000-00000000000a',
   'delivery_platform', 'platform_riders', 'ready', 10000, 0, 0,
   'fb120000-0000-4000-8000-000000000002', now() - interval '5 minutes', false, 20, false),
  ('fb12e000-0000-4000-8000-000000000002', 'fb12d000-0000-4000-8000-000000000002',
   'fb12b000-0000-4000-8000-00000000000a', 'fb12c000-0000-4000-8000-00000000000a',
   'delivery_platform', 'platform_riders', 'ready', 5000, 0, 0,
   null, now(), false, 20, false),
  ('fb12e000-0000-4000-8000-000000000003', 'fb12d000-0000-4000-8000-000000000003',
   'fb12b000-0000-4000-8000-00000000000a', 'fb12c000-0000-4000-8000-00000000000b',
   'delivery_platform', 'platform_riders', 'ready', 4000, 0, 0,
   'fb120000-0000-4000-8000-000000000002', now(), false, 20, false);

-- What case 4 depends on, read as superuser so the read itself cannot be
-- blocked by a policy: the free part's own columns, whether the pool's own
-- predicate calls it waiting, and rider B's online row. Used only in a failure
-- message, so a red run says which of the pool's preconditions was not met
-- instead of only that the list was empty.
create temp table d_154e as
  select p.status_code, p.fulfilment, p.delivery_mode, p.rider_id, p.is_held,
         p.needs_preparation,
         part_waiting_for_rider(p.fulfilment, p.delivery_mode, p.status_code,
                                p.rider_id, p.is_held, p.needs_preparation) as waiting
    from order_parts p
   where p.id = 'fb12e000-0000-4000-8000-000000000002';
grant all on d_154e to authenticated;
create temp table d_154f as
  select r.is_online, r.vendor_id, o.needs_confirmation_call, o.call_confirmed_at
    from riders r
    join orders o on o.id = 'fb12d000-0000-4000-8000-000000000002'
   where r.user_id = 'fb120000-0000-4000-8000-000000000003';
grant all on d_154f to authenticated;

-- ===== 1. the rider holding the part reads both pins =====
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fb120000-0000-4000-8000-000000000002"}', false);
create temp table c_154a as select rider_card_json('fb12e000-0000-4000-8000-000000000001') as j;
grant all on c_154a to authenticated;
select t_assert(
  (select round(((j -> 'branch_location' ->> 'lat')::numeric), 4) from c_154a) = 30.0400,
  'the branch pin is the branch latitude, 30.04');
select t_assert(
  (select round(((j -> 'branch_location' ->> 'lon')::numeric), 4) from c_154a) = 31.2500,
  'the branch pin is the branch longitude, 31.25');
select t_assert(
  (select round(((j -> 'customer_location' ->> 'lat')::numeric), 4) from c_154a) = 30.0500,
  'the customer pin is the order''s address latitude, 30.05');
select t_assert(
  (select round(((j -> 'customer_location' ->> 'lon')::numeric), 4) from c_154a) = 31.3000,
  'the customer pin is the order''s address longitude, 31.30');
select t_assert((select j ->> 'address_line' from c_154a) = '12 Nile St',
  'the text address is still sent beside the pin: the client keeps it as the fallback');

-- ===== 2. another approved rider gets no card, so no pin =====
select set_config('request.jwt.claims', '{"sub":"fb120000-0000-4000-8000-000000000003"}', false);
select t_assert(rider_card_json('fb12e000-0000-4000-8000-000000000001') is null,
  'a rider who does not hold the part gets no card at all, so the customer pin is not his to read');
-- The property the whole design rests on: a rider has no select policy on
-- orders, so the only way to a customer's pin is the gated card. This file is
-- where that invariant lives now: the day a rider select policy is added to
-- orders, every customer pin in the city is readable by every rider and this
-- assertion is what says so.
select t_assert((select count(*) from orders) = 0,
  'a plain select on orders returns nothing for a rider, so the pin is only ever read through rider_card_json');

-- ===== 3. an account that is not a rider gets no card either =====
select set_config('request.jwt.claims', '{"sub":"fb120000-0000-4000-8000-000000000001"}', false);
select t_assert(rider_card_json('fb12e000-0000-4000-8000-000000000001') is null,
  'the customer on the order is not a rider and gets no card');

-- ===== 4. the pool carries no pin =====
select set_config('request.jwt.claims', '{"sub":"fb120000-0000-4000-8000-000000000003"}', false);
create temp table p_154d as select rider_pool() as j;
grant all on p_154d to authenticated;
-- The suite runs every file against one database and earlier files leave pool
-- rows behind, so the pool is not empty apart from this fixture: the failed
-- run 48271360821 printed other orders in it. "Exactly one" was the wrong
-- assertion; the right one is that this file's own free ready bag is in it.
select t_assert(exists (select 1 from p_154d, jsonb_array_elements(j -> 'orders') e
                         where e ->> 'order_id' = 'fb12d000-0000-4000-8000-000000000002'),
  'the free ready bag is in the pool; part=' || (select row_to_json(d)::text from d_154e d)
  || ' rider=' || (select row_to_json(f)::text from d_154f f));
select t_assert(not (select jsonb_exists((select e from p_154d, jsonb_array_elements(j -> 'orders') e where e ->> 'order_id' = 'fb12d000-0000-4000-8000-000000000002'), 'customer_location')),
  'the pool card carries no customer pin key at all');
select t_assert(not (select jsonb_exists((select e from p_154d, jsonb_array_elements(j -> 'orders') e where e ->> 'order_id' = 'fb12d000-0000-4000-8000-000000000002'), 'branch_location')),
  'the pool card carries no branch pin key either: the pool is not where a route is read');
select t_assert((select jsonb_exists((select e from p_154d, jsonb_array_elements(j -> 'orders') e where e ->> 'order_id' = 'fb12d000-0000-4000-8000-000000000002') -> 'vendors' -> 0, 'branch_address')),
  'the pool still says the branch address as text, which is what it always sent');
select t_assert((select j::text not like '%customer_location%' from p_154d),
  'nothing anywhere in the pool payload names the customer''s pin');
select t_assert((select j::text not like '%address_location%' from p_154d),
  'nothing anywhere in the pool payload names the order''s address column');
select t_assert((select j::text not like '%"lat"%' from p_154d),
  'and nothing anywhere in it carries a latitude at all');

-- ===== 5. a delivered part keeps its card and loses the customer pin =====
select set_config('request.jwt.claims', '{"sub":"fb120000-0000-4000-8000-000000000002"}', false);
select rider_order_action('fb12e000-0000-4000-8000-000000000001', 'picked_up');
select rider_order_action('fb12e000-0000-4000-8000-000000000001', 'on_the_way');
select rider_order_action('fb12e000-0000-4000-8000-000000000001', 'delivered');
create temp table c_154b as select rider_card_json('fb12e000-0000-4000-8000-000000000001') as j;
grant all on c_154b to authenticated;
select t_assert((select j is not null from c_154b),
  'the card still answers after delivery, because the rider is still on the part');
select t_assert((select j -> 'customer_location' from c_154b) = 'null'::jsonb,
  'a finished delivery sends no customer pin: null, not a stale one');
select t_assert((select j -> 'branch_location' is not null from c_154b),
  'the branch pin stays, because a branch location is not a secret');

-- ===== 6. no pin and no branch location send null, never zeros =====
create temp table c_154c as select rider_card_json('fb12e000-0000-4000-8000-000000000003') as j;
grant all on c_154c to authenticated;
select t_assert((select j -> 'customer_location' from c_154c) = 'null'::jsonb,
  'an order placed without a pin sends null, not a point at 0,0');
select t_assert((select j -> 'branch_location' from c_154c) = 'null'::jsonb,
  'a branch with no location sends null');
select t_assert((select j ->> 'address_line' from c_154c) = '14 Nile St',
  'the text address is what is left to route by, so it is still there');
reset role;

rollback;
