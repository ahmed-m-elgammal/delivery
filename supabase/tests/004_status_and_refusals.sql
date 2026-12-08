-- derived status, append-only events, refusal flagging (tasks 0.9, 0.22)
insert into auth.users (id) values
  ('11111111-1111-1111-1111-111111111111'),
  ('22222222-2222-2222-2222-222222222222');
insert into users (id, auth_provider, display_name) values
  ('11111111-1111-1111-1111-111111111111', 'google', 'Customer'),
  ('22222222-2222-2222-2222-222222222222', 'google', 'Rider');
insert into vendors (id, type_code, slug, name, status) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'restaurant', 'test-resto',
   '{"ar": "مطعم", "en": "Resto"}', 'active');
insert into orders (id, customer_id, delivery_fee_total) values
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb',
   '11111111-1111-1111-1111-111111111111', 2500);
insert into order_parts (id, order_id, vendor_id, flow_code) values
  ('cccccccc-cccc-cccc-cccc-cccccccccccc',
   'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb',
   'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'delivery_platform');

-- events drive part status and the derived order status
insert into order_events (order_id, part_id, status_code, actor_role) values
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'cccccccc-cccc-cccc-cccc-cccccccccccc', 'placed', 'system');
select t_assert((select status_code from order_parts where id = 'cccccccc-cccc-cccc-cccc-cccccccccccc') = 'placed',
  'event sets part status');
select t_assert((select derived_status from orders where id = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb') = 'placed',
  'derived status is placed');
insert into order_events (order_id, part_id, status_code, actor_role) values
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'cccccccc-cccc-cccc-cccc-cccccccccccc', 'accepted', 'vendor_staff');
select t_assert((select accepted_at from order_parts where id = 'cccccccc-cccc-cccc-cccc-cccccccccccc') is not null,
  'accepted event stamps accepted_at');
insert into order_events (order_id, part_id, status_code, actor_role) values
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'cccccccc-cccc-cccc-cccc-cccccccccccc', 'delivered', 'rider');
select t_assert((select derived_status from orders where id = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb') = 'delivered',
  'all parts delivered means delivered');

-- append-only guard
do $$
begin
  begin
    update order_events set note = 'x' where order_id = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb';
    raise exception 'TEST FAILED: order_events allowed an update';
  exception when raise_exception then
    if sqlerrm not like 'append-only%' then raise; end if;
  end;
end $$;

-- refusal flagging: 2 refused orders inside 90 days flags the customer. The
-- count is of orders, not refusal rows (0092), so the second refusal below is
-- on a second order: a repeat refusal of the same order is one order.
insert into orders (id, customer_id, delivery_fee_total) values
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb0',
   '11111111-1111-1111-1111-111111111111', 2500);
insert into order_parts (id, order_id, vendor_id, flow_code) values
  ('cccccccc-cccc-cccc-cccc-ccccccccccc0',
   'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb0',
   'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'delivery_platform');
insert into refusals (part_id, customer_id) values
  ('cccccccc-cccc-cccc-cccc-cccccccccccc', '11111111-1111-1111-1111-111111111111');
select t_assert((select refusal_count from users where id = '11111111-1111-1111-1111-111111111111') = 1
  and not (select is_flagged from users where id = '11111111-1111-1111-1111-111111111111'),
  'one refusal does not flag');
-- the same order refused again: still one refused order, still not flagged
insert into refusals (part_id, customer_id) values
  ('cccccccc-cccc-cccc-cccc-cccccccccccc', '11111111-1111-1111-1111-111111111111');
select t_assert((select refusal_count from users where id = '11111111-1111-1111-1111-111111111111') = 1
  and not (select is_flagged from users where id = '11111111-1111-1111-1111-111111111111'),
  'a repeat refusal of one order does not count twice');
insert into refusals (part_id, customer_id) values
  ('cccccccc-cccc-cccc-cccc-ccccccccccc0', '11111111-1111-1111-1111-111111111111');
select t_assert((select refusal_count from users where id = '11111111-1111-1111-1111-111111111111') = 2
  and (select is_flagged from users where id = '11111111-1111-1111-1111-111111111111'),
  'two refused orders inside the window flag the customer');
