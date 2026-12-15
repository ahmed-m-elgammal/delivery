-- 0173: deleting an account wipes the saved address completely, and the order
-- keeps its own copy of where it went. Rolls back.
--
-- What is checked: the saved address row survives as a tombstone with no line,
-- no phone, no label, no map point and none of the four door details, while the
-- order placed from that address still carries its address line, phone, point
-- and door details, and another customer's address is untouched.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;
revoke update on users from authenticated;
grant update (locale) on users to authenticated;

insert into auth.users (id) values
  ('e1730000-0000-4000-8000-000000000001'),
  ('e1730000-0000-4000-8000-000000000002');
insert into users (id, auth_provider, display_name, email, phone, profile_complete) values
  ('e1730000-0000-4000-8000-000000000001', 'google', 'Wipe Test', 'wipe@example.com', '01000000099', true),
  ('e1730000-0000-4000-8000-000000000002', 'google', 'Other', 'other@example.com', '01000000098', true);

-- the customer's address, with everything a door can carry
insert into addresses (id, user_id, label, line, phone, location, is_default,
                       floor, apartment, landmark, note) values
  ('e1730000-0000-4000-8000-0000000000a1', 'e1730000-0000-4000-8000-000000000001',
   'Home', '12 Street 9, Arish', '01000000099',
   ST_GeogFromText('SRID=4326;POINT(33.8 31.1)'), true,
   '3', '12', 'beside the bakery', 'call when you arrive'),
  ('e1730000-0000-4000-8000-0000000000a2', 'e1730000-0000-4000-8000-000000000002',
   'Work', '5 Street 2, Arish', '01000000098',
   ST_GeogFromText('SRID=4326;POINT(33.7 31.2)'), true,
   '1', '4', 'next to the pharmacy', 'leave at the door');

-- an order placed from the customer's address: no parts, so nothing is in
-- progress and the delete is allowed. The four door columns are left out on
-- purpose: the snapshot trigger (0156:69-76) reads them from the address, so a
-- trigger that stopped copying would leave them null and this file would fail.
insert into orders (id, customer_id, address_id, address_line, address_phone,
                    address_location) values
  ('e1730000-0000-4000-8000-0000000000c1', 'e1730000-0000-4000-8000-000000000001',
   'e1730000-0000-4000-8000-0000000000a1', '12 Street 9, Arish', '01000000099',
   ST_GeogFromText('SRID=4326;POINT(33.8 31.1)'));

select t_assert(
  (select address_floor = '3' and address_apartment = '12'
          and address_landmark = 'beside the bakery'
          and address_note = 'call when you arrive'
     from orders where id = 'e1730000-0000-4000-8000-0000000000c1'),
  'the snapshot trigger copies the door details from the address at insert');

insert into device_tokens (user_id, fcm_token, platform) values
  ('e1730000-0000-4000-8000-000000000001', 'tok-wipe-1', 'android');

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"e1730000-0000-4000-8000-000000000001"}', false);
select delete_my_account();
reset role;

select t_assert(
  (select line is null and phone is null and label is null and location is null
          and floor is null and apartment is null and landmark is null
          and note is null and is_default is false and deleted_at is not null
     from addresses where id = 'e1730000-0000-4000-8000-0000000000a1'),
  'the saved address keeps no text, no phone, no point and no door details');

select t_assert(
  (select address_line = '12 Street 9, Arish' and address_phone = '01000000099'
          and address_location is not null and address_floor = '3'
          and address_apartment = '12' and address_landmark = 'beside the bakery'
          and address_note = 'call when you arrive'
     from orders where id = 'e1730000-0000-4000-8000-0000000000c1'),
  'the order keeps the delivery address and the door details it was placed with');

select t_assert(
  (select line = '5 Street 2, Arish' and phone = '01000000098'
          and location is not null and floor = '1' and apartment = '4'
          and landmark = 'next to the pharmacy' and note = 'leave at the door'
          and deleted_at is null
     from addresses where id = 'e1730000-0000-4000-8000-0000000000a2'),
  'another customer''s address is untouched');

select t_assert(
  (select display_name is null and email is null and phone is null
          and deleted_at is not null and not profile_complete
     from users where id = 'e1730000-0000-4000-8000-000000000001'),
  'the rest of the delete still runs: the profile no longer identifies anyone');

select t_assert(
  not exists (select 1 from device_tokens where user_id = 'e1730000-0000-4000-8000-000000000001'),
  'the rest of the delete still runs: push tokens are removed');

-- the point column has to allow null for any of this, and a new address still
-- needs one: add_address writes it and the app never saves an address without
select t_assert(
  (select is_nullable = 'YES'
     from information_schema.columns
    where table_schema = 'public' and table_name = 'addresses' and column_name = 'location'),
  'the saved address point can be null, so a deleted address can be emptied');

-- The guard the dropped not null used to give. It said a live address needs a
-- point until 0175; since Ali's decision of 15 Dec 2026 it says a live address
-- needs a line or a point, never neither. A client writes its own rows
-- (addresses_owner, 0017:80), so the guard still has to exist, and this file
-- keeps checking the tombstone half of it.
create or replace function t_try(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when check_violation then
  return 'check_violation';
when others then
  return 'error:' || sqlstate;
end $f$;

select t_assert(
  t_try($q$insert into addresses (id, user_id, label, line, phone, is_default)
            values ('e1730000-0000-4000-8000-0000000000a9',
                    'e1730000-0000-4000-8000-000000000002',
                    'No point', '12 Street 9, Arish', '01000000097', false)$q$)
    = 'ok',
  'a live address with a line and no point is allowed since 0175: a typed address is an address');

select t_assert(
  t_try($q$insert into addresses (id, user_id, label, line, phone, is_default)
            values ('e1730000-0000-4000-8000-0000000000a7',
                    'e1730000-0000-4000-8000-000000000002',
                    'Nothing', null, '01000000095', false)$q$)
    = 'check_violation',
  'a live address with neither a line nor a point is still refused');

select t_assert(
  t_try($q$insert into addresses (id, user_id, label, line, phone, is_default, deleted_at)
            values ('e1730000-0000-4000-8000-0000000000a8',
                    'e1730000-0000-4000-8000-000000000002',
                    'Gone', '12 Street 9, Arish', '01000000096', false, now())$q$)
    = 'ok',
  'a deleted address with no point is allowed, which is what a tombstone is');

select '119: all assertions passed' as result;

rollback;
