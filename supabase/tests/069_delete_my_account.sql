-- 0075: delete_my_account anonymizes the profile, refuses while an order is
-- still moving, and keeps order rows. Rolls back.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;
revoke update on users from authenticated;
grant update (locale) on users to authenticated;

insert into auth.users (id) values
  ('de000000-0000-4000-8000-000000000001'),
  ('de000000-0000-4000-8000-000000000002'),
  ('de000000-0000-4000-8000-000000000003');
insert into users (id, auth_provider, display_name, email, phone, profile_complete) values
  ('de000000-0000-4000-8000-000000000001', 'google', 'Del Test', 'del@example.com', '01000000001', true),
  ('de000000-0000-4000-8000-000000000002', 'google', 'Other', 'other@example.com', '01000000002', true),
  ('de000000-0000-4000-8000-000000000003', 'google', 'Busy', 'busy@example.com', '01000000003', true);
insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('de000000-0000-4000-8000-0000000000b1', 'restaurant', 'del-co', '{"ar": "أ", "en": "A"}', 'active', 'platform_riders');
insert into orders (id, customer_id) values
  ('de000000-0000-4000-8000-0000000000c1', 'de000000-0000-4000-8000-000000000003');
insert into order_parts (id, order_id, vendor_id, flow_code, status_code) values
  ('de000000-0000-4000-8000-0000000000d1', 'de000000-0000-4000-8000-0000000000c1',
   'de000000-0000-4000-8000-0000000000b1', 'delivery_platform', 'on_the_way');
insert into addresses (id, user_id, label, line, phone, location, is_default) values
  ('de000000-0000-4000-8000-0000000000a1', 'de000000-0000-4000-8000-000000000001',
   'Home', 'Street 1', '01000000001', ST_GeogFromText('SRID=4326;POINT(33.8 31.1)'), true),
  ('de000000-0000-4000-8000-0000000000a2', 'de000000-0000-4000-8000-000000000002',
   'Home', 'Street 2', '01000000002', ST_GeogFromText('SRID=4326;POINT(33.8 31.1)'), true);
insert into device_tokens (user_id, fcm_token, platform) values
  ('de000000-0000-4000-8000-000000000001', 'tok-del-1', 'android'),
  ('de000000-0000-4000-8000-000000000002', 'tok-del-2', 'android');

create or replace function t_del(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
when others then
  return 'error:' || sqlerrm;
end $f$;
grant execute on function t_del(text) to authenticated;

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"de000000-0000-4000-8000-000000000001"}', false);

select delete_my_account();

select t_assert((select display_name is null and email is null and phone is null
                        and deleted_at is not null and not profile_complete
                   from users where id = 'de000000-0000-4000-8000-000000000001'),
  'the profile no longer identifies the person');
select t_assert((select line is null and phone is null and label is null and deleted_at is not null
                   from addresses where id = 'de000000-0000-4000-8000-0000000000a1'),
  'the saved address is anonymized and soft-deleted');
select t_assert(not exists (select 1 from device_tokens where user_id = 'de000000-0000-4000-8000-000000000001'),
  'push tokens are removed');
-- 0174: a repeat is the retry path. The profile is already anonymous and only
-- the login delete is left, so the call succeeds instead of answering
-- 'profile_missing' and stranding a half-deleted account.
select t_assert(t_del('select delete_my_account()') = 'ok',
  'a second delete repeats the sweep instead of refusing');

select set_config('request.jwt.claims', '{"sub":"de000000-0000-4000-8000-000000000003"}', false);
select t_assert(t_del('select delete_my_account()') = 'delete_my_account:active_order',
  'an order that is on its way blocks the delete');
reset role;
select t_assert((select display_name = 'Busy' from users where id = 'de000000-0000-4000-8000-000000000003'),
  'a refused delete changes nothing');
update order_parts set status_code = 'delivered' where id = 'de000000-0000-4000-8000-0000000000d1';
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"de000000-0000-4000-8000-000000000003"}', false);
select delete_my_account();
reset role;
select t_assert((select deleted_at is not null and display_name is null from users where id = 'de000000-0000-4000-8000-000000000003'),
  'once the order is delivered the delete goes through');
select t_assert(exists (select 1 from orders where id = 'de000000-0000-4000-8000-0000000000c1'),
  'the order row is kept');
set role authenticated;

select set_config('request.jwt.claims', '', false);
select t_assert(t_del('select delete_my_account()') = 'delete_my_account:not_signed_in',
  'a signed-out caller is refused');

reset role;
select t_assert((select display_name = 'Other' from users where id = 'de000000-0000-4000-8000-000000000002'),
  'another customer is untouched');
select t_assert(exists (select 1 from device_tokens where user_id = 'de000000-0000-4000-8000-000000000002'),
  'another customer keeps their push token');

rollback;
