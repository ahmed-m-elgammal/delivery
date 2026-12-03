-- Review round 2: a held flagged order leaks nothing to vendor staff through
-- items, events or price events; the fee engine is not callable by clients.
insert into auth.users (id) values
  ('71111111-1111-1111-1111-111111111111'),
  ('72222222-2222-2222-2222-222222222222');
insert into users (id, auth_provider) values
  ('71111111-1111-1111-1111-111111111111', 'google'),
  ('72222222-2222-2222-2222-222222222222', 'google');
insert into vendors (id, type_code, slug, name, status) values
  ('7aaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'restaurant', 'held-resto', '{"en": "H"}', 'active');
insert into vendor_staff (vendor_id, user_id) values
  ('7aaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '72222222-2222-2222-2222-222222222222');
insert into orders (id, customer_id, needs_confirmation_call) values
  ('7c000000-0000-0000-0000-000000000001', '71111111-1111-1111-1111-111111111111', true);
insert into order_parts (id, order_id, vendor_id, flow_code) values
  ('7d000000-0000-0000-0000-000000000001', '7c000000-0000-0000-0000-000000000001',
   '7aaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'delivery_platform');
insert into order_items (id, part_id, item_name, quantity, unit_price, line_total) values
  ('7e000000-0000-0000-0000-000000000001', '7d000000-0000-0000-0000-000000000001',
   '{"en": "Secret soup"}', 1, 1000, 1000);
insert into order_events (order_id, part_id, status_code, actor_role) values
  ('7c000000-0000-0000-0000-000000000001', '7d000000-0000-0000-0000-000000000001', 'placed', 'system');
insert into order_item_price_events (order_item_id, final_total) values
  ('7e000000-0000-0000-0000-000000000001', 1100);

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"72222222-2222-2222-2222-222222222222"}', false);
select t_assert((select count(*) from order_parts where id = '7d000000-0000-0000-0000-000000000001') = 0,
  'held order part hidden from vendor staff');
select t_assert((select count(*) from order_items where id = '7e000000-0000-0000-0000-000000000001') = 0,
  'held order items hidden from vendor staff');
select t_assert((select count(*) from order_events where order_id = '7c000000-0000-0000-0000-000000000001') = 0,
  'held order events hidden from vendor staff');
select t_assert((select count(*) from order_item_price_events) = 0,
  'held order price events hidden from vendor staff');
reset role;

-- after Ali approves the call, the vendor sees the order
update orders set call_confirmed_at = now() where id = '7c000000-0000-0000-0000-000000000001';
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"72222222-2222-2222-2222-222222222222"}', false);
select t_assert((select count(*) from order_items where id = '7e000000-0000-0000-0000-000000000001') = 1,
  'approved held order becomes visible to vendor staff');
reset role;

-- fee engine is server-only
set role authenticated;
do $$
begin
  begin
    perform calc_delivery_fee('[{"distance_km": 1}]');
    raise exception 'TEST FAILED: client called calc_delivery_fee';
  exception when insufficient_privilege then
    null;
  end;
end $$;
reset role;
-- server side still works
select t_assert((calc_delivery_fee('[{"distance_km": 1}]') ->> 'fee_piasters') is not null,
  'server can still call calc_delivery_fee');
