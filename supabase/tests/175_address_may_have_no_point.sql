-- 0175: an address may be saved without a map point, and the mark reaches the
-- rider.
--
--   1. add_address saves a typed address with no coordinates, and the row
--      carries a null point, not a placeholder.
--   2. Half a point is still refused, and so is a point that cannot be one:
--      (0, 0) and an out-of-range pair answer the same code as before.
--   3. A point that is given is still stored exactly as it was.
--   4. The table guard says what was meant: a live address needs a line or a
--      point, never neither, and a tombstone needs neither.
--   5. profile_status counts a point-less address as an address, so the
--      profile gate does not send the customer round again.
--   6. rider_card_json sends customer_location null for that order and the
--      typed line beside it: the card can say there is no pin and still say
--      where to go.
-- Self-contained: ids use the fc175 prefix, and it rolls back.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

-- 1 customer, 2 rider
insert into auth.users (id) values
  ('fc175000-0000-4000-8000-000000000001'),
  ('fc175000-0000-4000-8000-000000000002');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fc175000-0000-4000-8000-000000000001', 'google', true, 'Customer 175', '01000001751'),
  ('fc175000-0000-4000-8000-000000000002', 'google', true, 'Rider 175', '01000001752');
insert into user_roles (user_id, role, status) values
  ('fc175000-0000-4000-8000-000000000002', 'rider', 'approved');
insert into riders (user_id, is_online, vendor_id) values
  ('fc175000-0000-4000-8000-000000000002', true, null);
insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('fc175b00-0000-4000-8000-00000000000a', 'restaurant', 'no-point-175',
   '{"ar": "أ", "en": "Vendor 175"}', 'active', 'platform_riders');
insert into vendor_branches (id, vendor_id, name, address, phones, location) values
  ('fc175c00-0000-4000-8000-00000000000a', 'fc175b00-0000-4000-8000-00000000000a',
   'Main', '9 Road 233', array['0222222222'], null);

create temp table made_addr_175 (id uuid, line text);
grant all on made_addr_175 to authenticated;

set role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"fc175000-0000-4000-8000-000000000001"}', false);

-- 1. a typed address with no point saves, and the point is null
select t_assert(
  t_ms($q$select add_address('12 Street 9, Arish', '01000000001',
                             null, null, 'home', true)$q$) = 'ok',
  'a typed address with no coordinates saves');
insert into made_addr_175
  select a.id, '12 Street 9, Arish'
    from addresses a where a.line = '12 Street 9, Arish'
     and a.user_id = 'fc175000-0000-4000-8000-000000000001';
select t_assert(
  (select count(*) from addresses
    where id = (select id from made_addr_175 where line = '12 Street 9, Arish')) = 1,
  'the address is written');
select t_assert(
  (select location is null from addresses
    where id = (select id from made_addr_175 where line = '12 Street 9, Arish')),
  'no point is stored as null, never a placeholder point');
select t_assert(
  (select is_default from addresses
    where id = (select id from made_addr_175 where line = '12 Street 9, Arish')),
  'a point-less address is still the customer''s default, so checkout has one');

-- 2. half a point, and a point that cannot be one, are refused as before
select t_assert(
  t_ms($q$select add_address('14 Street 9', '01000000002', 31.04, null)$q$)
    = 'add_address:invalid_location',
  'a latitude with no longitude is refused');
select t_assert(
  t_ms($q$select add_address('14 Street 9', '01000000002', null, 31.23)$q$)
    = 'add_address:invalid_location',
  'a longitude with no latitude is refused');
select t_assert(
  t_ms($q$select add_address('14 Street 9', '01000000002', 0, 0)$q$)
    = 'add_address:invalid_location',
  'the (0, 0) a device reports with no fix is still refused');
select t_assert(
  t_ms($q$select add_address('14 Street 9', '01000000002', 91, 31.23)$q$)
    = 'add_address:invalid_location',
  'a latitude off the globe is still refused');
select t_assert(
  (select count(*) from addresses
    where user_id = 'fc175000-0000-4000-8000-000000000001') = 1,
  'a refused address writes no row');

-- 3. a point that is given is stored as it always was
insert into made_addr_175
  select a.id, '16 Street 9'
    from add_address('16 Street 9', '01000000003', 31.04, 31.23, null, false) as a(id);
do $loc$
begin
  if exists (select 1 from pg_extension where extname = 'postgis') then
    perform t_assert(
      (select round(st_y(location::geometry)::numeric, 4) = 31.0400
              and round(st_x(location::geometry)::numeric, 4) = 31.2300
         from addresses
        where id = (select id from made_addr_175 where line = '16 Street 9')),
      'a point that is given is still built from the two numbers');
  else
    perform t_assert(
      (select round((location::point)[1]::numeric, 4) = 31.0400
              and round((location::point)[0]::numeric, 4) = 31.2300
         from addresses
        where id = (select id from made_addr_175 where line = '16 Street 9')),
      'a point that is given is still built from the two numbers');
  end if;
end $loc$;

-- 5. the profile gate still sees an address
select t_assert(
  (profile_status() ->> 'address')::boolean,
  'a point-less address counts as an address, so the gate does not re-ask');

-- 6. the mark: the card sends a null customer_location and the typed line
reset role;
insert into orders (id, customer_id, address_id, address_line, address_phone,
                    address_location, items_total, delivery_fee_total,
                    total_payable)
select 'fc175d00-0000-4000-8000-000000000001',
       'fc175000-0000-4000-8000-000000000001',
       a.id, a.line, a.phone, a.location, 10000, 2000, 12000
  from addresses a
 where a.id = (select id from made_addr_175 where line = '12 Street 9, Arish');
select t_assert(
  (select address_location is null from orders
    where id = 'fc175d00-0000-4000-8000-000000000001'),
  'the order copies the absent point as null');

insert into order_parts (id, order_id, vendor_id, branch_id, flow_code, delivery_mode,
                         status_code, items_total, vendor_discount, promo_discount,
                         rider_id, ready_at, is_held, commission_pct, needs_preparation)
values
  ('fc175e00-0000-4000-8000-000000000001', 'fc175d00-0000-4000-8000-000000000001',
   'fc175b00-0000-4000-8000-00000000000a', 'fc175c00-0000-4000-8000-00000000000a',
   'delivery_platform', 'platform_riders', 'ready', 10000, 0, 0,
   'fc175000-0000-4000-8000-000000000002', now(), false, 20, false);

set role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"fc175000-0000-4000-8000-000000000002"}', false);
select t_assert(
  (rider_card_json('fc175e00-0000-4000-8000-000000000001') -> 'customer_location')
    = 'null'::jsonb,
  'the card sends a null customer_location, which is how it says there is no pin');
select t_assert(
  (rider_card_json('fc175e00-0000-4000-8000-000000000001') ->> 'address_line')
    = '12 Street 9, Arish',
  'the rider still reads the address the customer typed');

-- 4. the table guard, for a client writing its own row through PostgREST
reset role;
create or replace function t_try175(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when check_violation then
  return 'check_violation';
when others then
  return 'error:' || sqlstate;
end $f$;
grant execute on function t_try175(text) to authenticated;

set role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"fc175000-0000-4000-8000-000000000001"}', false);

select t_assert(
  t_try175($q$insert into addresses (id, user_id, label, line, phone, is_default)
                 values ('fc175a00-0000-4000-8000-0000000000a1',
                         'fc175000-0000-4000-8000-000000000001',
                         'Typed', '20 Street 4, Arish', '01000000097', false)$q$)
    = 'ok',
  'a live address with a line and no point is accepted');
select t_assert(
  t_try175($q$insert into addresses (id, user_id, label, line, phone, is_default)
                 values ('fc175a00-0000-4000-8000-0000000000a2',
                         'fc175000-0000-4000-8000-000000000001',
                         'Empty', null, '01000000097', false)$q$)
    = 'check_violation',
  'a live address with neither a line nor a point is refused: it would say nowhere to go');
select t_assert(
  t_try175($q$insert into addresses (id, user_id, label, line, phone, is_default,
                                     deleted_at)
                 values ('fc175a00-0000-4000-8000-0000000000a3',
                         'fc175000-0000-4000-8000-000000000001',
                         null, null, null, false, now())$q$)
    = 'ok',
  'a tombstone needs neither a line nor a point, so a deleted address can be emptied');

rollback;
