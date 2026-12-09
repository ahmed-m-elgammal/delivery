-- 0156 + 0157: the four parts of a door reach the rider who is going to it.
--
--   1. add_address stores the floor, the flat, the landmark and the note,
--      trimmed, and stores a blank part as null rather than an empty string.
--   2. a part over its cap is refused with the code the app can say, and
--      nothing is written.
--   3. the order copies the four from the address it names, at insert; an
--      order placed with no address keeps four nulls.
--   4. rider_card_json sends all four to the rider holding the bag, the
--      customer's note included.
--   5. a part whose order has no address details sends nulls, not ''.
-- Self-contained: ids use the fc16 prefix, and it rolls back.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

-- 1 customer, 2 rider A (holds both bags)
insert into auth.users (id) values
  ('fc160000-0000-4000-8000-000000000001'),
  ('fc160000-0000-4000-8000-000000000002');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fc160000-0000-4000-8000-000000000001', 'google', true, 'Customer 156', '01000001561'),
  ('fc160000-0000-4000-8000-000000000002', 'google', true, 'Rider A 156', '01000001562');
insert into user_roles (user_id, role, status) values
  ('fc160000-0000-4000-8000-000000000002', 'rider', 'approved');
insert into riders (user_id, is_online, vendor_id) values
  ('fc160000-0000-4000-8000-000000000002', true, null);
insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('fc16b000-0000-4000-8000-00000000000a', 'restaurant', 'addr-156',
   '{"ar": "أ", "en": "Vendor 156"}', 'active', 'platform_riders');
-- the branch needs no pin here: this file is about the door, not the route
insert into vendor_branches (id, vendor_id, name, address, phones, location) values
  ('fc16c000-0000-4000-8000-00000000000a', 'fc16b000-0000-4000-8000-00000000000a',
   'Main', '9 Road 233', array['0222222222'], null);

-- the two addresses this file saves, found by their own line, since the
-- suite shares one session and a temp table outlives the rollback
create temp table made_addr_156 (id uuid, line text);
grant all on made_addr_156 to authenticated;

set role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"fc160000-0000-4000-8000-000000000001"}', false);

-- 1. the four parts are stored as typed, trimmed
insert into made_addr_156
  select a.id, '12 Street 9'
    from add_address('12 Street 9', '01000000001', 31.04, 31.23, 'home', true,
         ' 3 ', '7', 'next to El Nour pharmacy',
         'Doorbell does not work') as a(id);
select t_assert(
  (select floor from addresses
      where id = (select id from made_addr_156 where line = '12 Street 9')) = '3',
  'the floor is stored, trimmed');
select t_assert(
  (select apartment from addresses
      where id = (select id from made_addr_156 where line = '12 Street 9')) = '7',
  'the flat is stored');
select t_assert(
  (select landmark from addresses
      where id = (select id from made_addr_156 where line = '12 Street 9'))
    = 'next to El Nour pharmacy',
  'the landmark is stored');
select t_assert(
  (select note from addresses
      where id = (select id from made_addr_156 where line = '12 Street 9'))
    = 'Doorbell does not work',
  'the note is stored');

-- a blank part is null, so "no floor" has one spelling and not two
insert into made_addr_156
  select a.id, '14 Street 9'
    from add_address('14 Street 9', '01000000002', 31.05, 31.24, null, false,
         '   ', null, null, null) as a(id);
select t_assert(
  (select floor from addresses
      where id = (select id from made_addr_156 where line = '14 Street 9')) is null,
  'a blank floor is stored as null, not an empty string');

-- 2. the caps, refused with a code and nothing written
select t_assert(
  t_ms(format($q$select add_address('12 Street 9', '01000000001', 31.04, 31.23,
    null, false, %L)$q$, repeat('3', 21))) = 'add_address:details_too_long',
  'a 21-character floor is refused with a code');
select t_assert(
  t_ms(format($q$select add_address('12 Street 9', '01000000001', 31.04, 31.23,
    null, false, null, null, %L)$q$, repeat('x', 121))) = 'add_address:details_too_long',
  'a 121-character landmark is refused with a code');
select t_assert(
  t_ms(format($q$select add_address('12 Street 9', '01000000001', 31.04, 31.23,
    null, false, null, null, null, %L)$q$, repeat('x', 201))) = 'add_address:details_too_long',
  'a 201-character note is refused with a code');
select t_assert(
  (select count(*) from addresses where user_id =
     'fc160000-0000-4000-8000-000000000001') = 2,
  'a refused address writes no row');

reset role;

-- 3. the order copies the four from the address it names, at insert
insert into orders (id, customer_id, address_id, address_line, address_phone,
                    items_total, delivery_fee_total, total_payable)
select 'fc16d000-0000-4000-8000-000000000001',
       'fc160000-0000-4000-8000-000000000001',
       a.id, a.line, a.phone, 10000, 2000, 12000
  from addresses a
 where a.id = (select id from made_addr_156 where line = '12 Street 9');
select t_assert(
  (select address_floor from orders
    where id = 'fc16d000-0000-4000-8000-000000000001') = '3',
  'the order keeps the floor the address had when it was placed');
select t_assert(
  (select address_apartment from orders
    where id = 'fc16d000-0000-4000-8000-000000000001') = '7',
  'the order keeps the flat');
select t_assert(
  (select address_landmark from orders
    where id = 'fc16d000-0000-4000-8000-000000000001') = 'next to El Nour pharmacy',
  'the order keeps the landmark');
select t_assert(
  (select address_note from orders
    where id = 'fc16d000-0000-4000-8000-000000000001') = 'Doorbell does not work',
  'the order keeps the note');

-- a pickup order, and any order placed before 0156, carries four nulls
insert into orders (id, customer_id, address_line, address_phone,
                    items_total, delivery_fee_total, total_payable) values
  ('fc16d000-0000-4000-8000-000000000002', 'fc160000-0000-4000-8000-000000000001',
   null, null, 4000, 2000, 6000);
select t_assert(
  (select address_floor from orders
    where id = 'fc16d000-0000-4000-8000-000000000002') is null,
  'an order with no address keeps a null floor');

insert into order_parts (id, order_id, vendor_id, branch_id, flow_code, delivery_mode,
                         status_code, items_total, vendor_discount, promo_discount,
                         rider_id, ready_at, is_held, commission_pct, needs_preparation) values
  ('fc16e000-0000-4000-8000-000000000001', 'fc16d000-0000-4000-8000-000000000001',
   'fc16b000-0000-4000-8000-00000000000a', 'fc16c000-0000-4000-8000-00000000000a',
   'delivery_platform', 'platform_riders', 'ready', 10000, 0, 0,
   'fc160000-0000-4000-8000-000000000002', now(), false, 20, false),
  ('fc16e000-0000-4000-8000-000000000002', 'fc16d000-0000-4000-8000-000000000002',
   'fc16b000-0000-4000-8000-00000000000a', 'fc16c000-0000-4000-8000-00000000000a',
   'delivery_platform', 'platform_riders', 'ready', 4000, 0, 0,
   'fc160000-0000-4000-8000-000000000002', now(), false, 20, false);

-- 4 and 5. the card sends all four to the rider holding the bag
set role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"fc160000-0000-4000-8000-000000000002"}', false);

select t_assert(
  rider_card_json('fc16e000-0000-4000-8000-000000000001') ? 'address_floor',
  'the card names the floor key');
select t_assert(
  (rider_card_json('fc16e000-0000-4000-8000-000000000001') ->> 'address_floor') = '3',
  'the rider reads the floor');
select t_assert(
  (rider_card_json('fc16e000-0000-4000-8000-000000000001') ->> 'address_apartment') = '7',
  'the rider reads the flat');
select t_assert(
  (rider_card_json('fc16e000-0000-4000-8000-000000000001') ->> 'address_landmark')
    = 'next to El Nour pharmacy',
  'the rider reads the landmark');
select t_assert(
  (rider_card_json('fc16e000-0000-4000-8000-000000000001') ->> 'address_note')
    = 'Doorbell does not work',
  'the rider reads the note in the customer''s own words');
select t_assert(
  (rider_card_json('fc16e000-0000-4000-8000-000000000002') ->> 'address_floor') is null,
  'a bag with no address details sends a null floor');
select t_assert(
  (rider_card_json('fc16e000-0000-4000-8000-000000000002') ->> 'address_note') is null,
  'a bag with no address details sends a null note, not an empty string');

rollback;
