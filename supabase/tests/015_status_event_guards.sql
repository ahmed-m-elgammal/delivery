-- review items 6 and 11: mixed-terminal derivation and event validation
insert into auth.users (id) values ('8f300000-0000-4000-8000-000000000001');
insert into users (id, auth_provider) values
  ('8f300000-0000-4000-8000-000000000001', 'google');
insert into vendors (id, type_code, slug, name, status) values
  ('8f300000-0000-4000-8000-000000000010', 'restaurant', 'guard-resto',
   '{"en": "G"}', 'active');

-- item 6: one part delivered, one cancelled -> the order is delivered
insert into orders (id, customer_id) values
  ('8f300000-0000-4000-8000-000000000020', '8f300000-0000-4000-8000-000000000001');
insert into order_parts (id, order_id, vendor_id, flow_code) values
  ('8f300000-0000-4000-8000-000000000021', '8f300000-0000-4000-8000-000000000020',
   '8f300000-0000-4000-8000-000000000010', 'delivery_platform'),
  ('8f300000-0000-4000-8000-000000000022', '8f300000-0000-4000-8000-000000000020',
   '8f300000-0000-4000-8000-000000000010', 'delivery_platform');
insert into order_events (order_id, part_id, status_code, actor_role) values
  ('8f300000-0000-4000-8000-000000000020', '8f300000-0000-4000-8000-000000000021', 'delivered', 'rider');
insert into order_events (order_id, part_id, status_code, actor_role) values
  ('8f300000-0000-4000-8000-000000000020', '8f300000-0000-4000-8000-000000000022', 'cancelled', 'system');
select t_assert((select derived_status from orders
   where id = '8f300000-0000-4000-8000-000000000020') = 'delivered',
  'mixed terminal with a delivery derives delivered');

-- item 6: all cancelled stays cancelled
insert into orders (id, customer_id) values
  ('8f300000-0000-4000-8000-000000000030', '8f300000-0000-4000-8000-000000000001');
insert into order_parts (id, order_id, vendor_id, flow_code) values
  ('8f300000-0000-4000-8000-000000000031', '8f300000-0000-4000-8000-000000000030',
   '8f300000-0000-4000-8000-000000000010', 'delivery_platform');
insert into order_events (order_id, part_id, status_code, actor_role) values
  ('8f300000-0000-4000-8000-000000000030', '8f300000-0000-4000-8000-000000000031', 'rejected', 'vendor_staff');
select t_assert((select derived_status from orders
   where id = '8f300000-0000-4000-8000-000000000030') = 'cancelled',
  'rejected parts derive cancelled');

-- item 11: a step outside the part's flow raises
do $$
begin
  begin
    insert into order_events (order_id, part_id, status_code, actor_role) values
      ('8f300000-0000-4000-8000-000000000030', '8f300000-0000-4000-8000-000000000031', 'ready_for_pickup', 'vendor_staff');
  exception when others then
    return;
  end;
  raise exception 'TEST FAILED: out-of-flow status must raise';
end $$;

-- item 11: a role not in set_by_roles raises
insert into orders (id, customer_id) values
  ('8f300000-0000-4000-8000-000000000040', '8f300000-0000-4000-8000-000000000001');
insert into order_parts (id, order_id, vendor_id, flow_code) values
  ('8f300000-0000-4000-8000-000000000041', '8f300000-0000-4000-8000-000000000040',
   '8f300000-0000-4000-8000-000000000010', 'delivery_platform');
do $$
begin
  begin
    insert into order_events (order_id, part_id, status_code, actor_role) values
      ('8f300000-0000-4000-8000-000000000040', '8f300000-0000-4000-8000-000000000041', 'delivered', 'vendor_staff');
  exception when others then
    return;
  end;
  raise exception 'TEST FAILED: vendor_staff cannot set delivered';
end $$;

-- item 11: no moves out of a terminal state
insert into order_events (order_id, part_id, status_code, actor_role) values
  ('8f300000-0000-4000-8000-000000000040', '8f300000-0000-4000-8000-000000000041', 'delivered', 'rider');
do $$
begin
  begin
    insert into order_events (order_id, part_id, status_code, actor_role) values
      ('8f300000-0000-4000-8000-000000000040', '8f300000-0000-4000-8000-000000000041', 'cancelled', 'system');
  exception when others then
    return;
  end;
  raise exception 'TEST FAILED: a terminal part must not move';
end $$;
