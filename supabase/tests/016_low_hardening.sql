-- review items 17, 18, 19, 23
insert into auth.users (id) values
  ('8ff00000-0000-4000-8000-000000000001'),
  ('8ff00000-0000-4000-8000-000000000002');
insert into users (id, auth_provider) values
  ('8ff00000-0000-4000-8000-000000000001', 'google'),
  ('8ff00000-0000-4000-8000-000000000002', 'google');

-- 17: users can set read_at on their own notification, nothing else
insert into notifications (id, user_id, type) values
  ('8ff00000-0000-4000-8000-000000000010', '61111111-1111-1111-1111-111111111111', 'order_status');
grant update (read_at) on notifications to authenticated;
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"61111111-1111-1111-1111-111111111111"}', false);
update notifications set read_at = now()
 where id = '8ff00000-0000-4000-8000-000000000010';
select t_assert((select read_at from notifications
   where id = '8ff00000-0000-4000-8000-000000000010') is not null,
  'user marks own notification read');
do $$
begin
  begin
    update notifications set type = 'x'
     where id = '8ff00000-0000-4000-8000-000000000010';
  exception when insufficient_privilege then
    return;
  end;
  raise exception 'TEST FAILED: user changed a notification column';
end $$;
reset role;

-- 18: invalid promo responses carry no promo_id, whatever the reason
insert into promos (code, source, applies_to, discount_type, value, starts_at, expires_at, status, funded_by)
values ('GONE10', 'platform', 'products', 'percent', 10,
        now() - interval '10 days', now() - interval '1 day', 'active', 'platform');
select t_assert((price_promo('GONE10', '8ff00000-0000-4000-8000-000000000001',
  '[]', 1000) -> 'promo_id') is null,
  'expired promo leaks no promo_id');
select t_assert((price_promo('NOSUCH', '8ff00000-0000-4000-8000-000000000001',
  '[]', 1000) -> 'promo_id') is null,
  'unknown code leaks no promo_id');

-- 19: re-registering a token moves it to the latest user
grant execute on function register_device_token(text, text, text) to authenticated;
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"8ff00000-0000-4000-8000-000000000001"}', false);
select register_device_token('tok-abc', 'android');
reset role;
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"8ff00000-0000-4000-8000-000000000002"}', false);
select register_device_token('tok-abc', 'android');
reset role;
select t_assert((select user_id from device_tokens where fcm_token = 'tok-abc')
   = '8ff00000-0000-4000-8000-000000000002',
  'the token moves to the latest registrant');
select t_assert((select count(*) from device_tokens where fcm_token = 'tok-abc') = 1,
  'the token stays unique');

-- 23: platform and vendor riders never mix in one order
insert into orders (id, customer_id) values
  ('8ff00000-0000-4000-8000-000000000020', '8ff00000-0000-4000-8000-000000000001');
insert into order_parts (id, order_id, vendor_id, flow_code, delivery_mode) values
  ('8ff00000-0000-4000-8000-000000000021', '8ff00000-0000-4000-8000-000000000020',
   '6aaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'delivery_platform', 'platform_riders');
do $$
begin
  begin
    insert into order_parts (id, order_id, vendor_id, flow_code, delivery_mode) values
      ('8ff00000-0000-4000-8000-000000000022', '8ff00000-0000-4000-8000-000000000020',
       '6aaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'delivery_own_rider', 'own_riders');
  exception when others then
    return;
  end;
  raise exception 'TEST FAILED: mixed delivery modes in one order';
end $$;
