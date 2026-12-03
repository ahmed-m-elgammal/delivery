-- Extra edge tests: refusal flagging window, derived status, pickup flow (rules-v1 sections 7 and 9). Rolls back.
begin;
update settings set value = '2' where key = 'refusal_flag_count';
update settings set value = '90' where key = 'refusal_window_days';
insert into auth.users (id) values ('b1b1b1b1-0000-0000-0000-000000000001'), ('b1b1b1b1-0000-0000-0000-000000000002');
insert into users (id, auth_provider) values
  ('b1b1b1b1-0000-0000-0000-000000000001', 'google'), ('b1b1b1b1-0000-0000-0000-000000000002', 'google');
insert into vendors (id, type_code, slug, name, status) values
  ('b2b2b2b2-0000-0000-0000-000000000001', 'restaurant', 're-v1', '{"en":"A"}', 'active'),
  ('b2b2b2b2-0000-0000-0000-000000000002', 'restaurant', 're-v2', '{"en":"B"}', 'active');
insert into orders (id, customer_id) values
  ('b3b3b3b3-0000-0000-0000-000000000001', 'b1b1b1b1-0000-0000-0000-000000000001'),
  ('b3b3b3b3-0000-0000-0000-000000000002', 'b1b1b1b1-0000-0000-0000-000000000001'),
  ('b3b3b3b3-0000-0000-0000-000000000003', 'b1b1b1b1-0000-0000-0000-000000000001'),
  ('b3b3b3b3-0000-0000-0000-000000000004', 'b1b1b1b1-0000-0000-0000-000000000002');
insert into order_parts (id, order_id, vendor_id, flow_code) values
  ('b4b4b4b4-0000-0000-0000-000000000001', 'b3b3b3b3-0000-0000-0000-000000000001', 'b2b2b2b2-0000-0000-0000-000000000001', 'delivery_platform'),
  ('b4b4b4b4-0000-0000-0000-000000000002', 'b3b3b3b3-0000-0000-0000-000000000002', 'b2b2b2b2-0000-0000-0000-000000000001', 'delivery_platform'),
  ('b4b4b4b4-0000-0000-0000-000000000003', 'b3b3b3b3-0000-0000-0000-000000000003', 'b2b2b2b2-0000-0000-0000-000000000001', 'delivery_platform'),
  ('b4b4b4b4-0000-0000-0000-000000000004', 'b3b3b3b3-0000-0000-0000-000000000004', 'b2b2b2b2-0000-0000-0000-000000000001', 'delivery_platform');

-- one refusal: counted, not flagged
insert into refusals (part_id, customer_id, at) values ('b4b4b4b4-0000-0000-0000-000000000001', 'b1b1b1b1-0000-0000-0000-000000000001', now());
select t_assert((select refusal_count from users where id = 'b1b1b1b1-0000-0000-0000-000000000001') = 1
  and not (select is_flagged from users where id = 'b1b1b1b1-0000-0000-0000-000000000001'), 'one refusal: counted, not flagged');
-- second refusal: flagged (example in rules section 7.5)
insert into refusals (part_id, customer_id, at) values ('b4b4b4b4-0000-0000-0000-000000000002', 'b1b1b1b1-0000-0000-0000-000000000001', now());
select t_assert((select is_flagged from users where id = 'b1b1b1b1-0000-0000-0000-000000000001'), 'two refusals flag the customer');
-- other customer unaffected
select t_assert(not (select is_flagged from users where id = 'b1b1b1b1-0000-0000-0000-000000000002'), 'refusals do not flag another customer');

-- rolling window: an old refusal (100 days ago) does not count
delete from refusals;
update users set is_flagged = false, refusal_count = 0;
insert into refusals (part_id, customer_id, at) values ('b4b4b4b4-0000-0000-0000-000000000001', 'b1b1b1b1-0000-0000-0000-000000000002', now() - interval '100 days');
insert into refusals (part_id, customer_id, at) values ('b4b4b4b4-0000-0000-0000-000000000004', 'b1b1b1b1-0000-0000-0000-000000000002', now());
select t_assert((select refusal_count from users where id = 'b1b1b1b1-0000-0000-0000-000000000002') = 1
  and not (select is_flagged from users where id = 'b1b1b1b1-0000-0000-0000-000000000002'),
  'a refusal older than the window does not count toward the flag');
-- window setting is honored
update settings set value = '200' where key = 'refusal_window_days';
insert into refusals (part_id, customer_id, at) values ('b4b4b4b4-0000-0000-0000-000000000003', 'b1b1b1b1-0000-0000-0000-000000000002', now());
select t_assert((select is_flagged from users where id = 'b1b1b1b1-0000-0000-0000-000000000002'), 'widening the window counts the old refusal too');
-- flag count setting is honored
update settings set value = '3' where key = 'refusal_flag_count';
insert into refusals (part_id, customer_id, at) values ('b4b4b4b4-0000-0000-0000-000000000002', 'b1b1b1b1-0000-0000-0000-000000000001', now());
select t_assert(not (select is_flagged from users where id = 'b1b1b1b1-0000-0000-0000-000000000001'), 'flag count 3: one refusal does not flag');

-- derived status: multi-part order
insert into order_events (order_id, part_id, status_code, actor_role) values
  ('b3b3b3b3-0000-0000-0000-000000000001', 'b4b4b4b4-0000-0000-0000-000000000001', 'placed', 'system');
update order_parts set vendor_id = 'b2b2b2b2-0000-0000-0000-000000000002' where id = 'b4b4b4b4-0000-0000-0000-000000000002';
insert into order_parts (id, order_id, vendor_id, flow_code) values
  ('b4b4b4b4-0000-0000-0000-000000000011', 'b3b3b3b3-0000-0000-0000-000000000001', 'b2b2b2b2-0000-0000-0000-000000000002', 'delivery_platform');
insert into order_events (order_id, part_id, status_code, actor_role) values
  ('b3b3b3b3-0000-0000-0000-000000000001', 'b4b4b4b4-0000-0000-0000-000000000011', 'placed', 'system'),
  ('b3b3b3b3-0000-0000-0000-000000000001', 'b4b4b4b4-0000-0000-0000-000000000001', 'accepted', 'vendor_staff');
select t_assert((select derived_status from orders where id = 'b3b3b3b3-0000-0000-0000-000000000001') = 'placed',
  'derived status is the earliest active part (placed)');
insert into order_events (order_id, part_id, status_code, actor_role) values
  ('b3b3b3b3-0000-0000-0000-000000000001', 'b4b4b4b4-0000-0000-0000-000000000011', 'rejected', 'vendor_staff'),
  ('b3b3b3b3-0000-0000-0000-000000000001', 'b4b4b4b4-0000-0000-0000-000000000001', 'preparing', 'vendor_staff');
select t_assert((select derived_status from orders where id = 'b3b3b3b3-0000-0000-0000-000000000001') = 'preparing',
  'rejected part is ignored; the live part decides (Q21 continue)');
insert into order_events (order_id, part_id, status_code, actor_role) values
  ('b3b3b3b3-0000-0000-0000-000000000001', 'b4b4b4b4-0000-0000-0000-000000000001', 'cancelled', 'admin');
select t_assert((select derived_status from orders where id = 'b3b3b3b3-0000-0000-0000-000000000001') = 'cancelled',
  'all parts cancelled or rejected means cancelled');
select t_assert(derive_order_status('00000000-0000-0000-0000-000000000000') is null, 'unknown order has no status');

-- flows: pickup never needs a rider and skips delivery steps; delivery flows have no collected step
select t_assert(not exists (select 1 from status_steps where flow_code = 'pickup' and code in ('picked_up','on_the_way','delivered')),
  'pickup flow has no delivery steps');
select t_assert(exists (select 1 from status_steps where flow_code = 'pickup' and code = 'collected' and is_terminal),
  'pickup ends at collected');
select t_assert(not exists (select 1 from status_steps where flow_code like 'delivery%' and code in ('collected','ready_for_pickup')),
  'delivery flows have no pickup steps');
-- every flow has exactly one placed step first and only terminal steps at the end
select t_assert((select bool_and(first_code = 'placed') from (select flow_code, (array_agg(code order by position))[1] first_code from status_steps group by flow_code) s),
  'every flow starts at placed');
-- pickup part cannot have a rider or a delivery fee step (schema check)
do $$ begin
  begin
    insert into order_parts (order_id, vendor_id, flow_code, fulfilment, delivery_fee_step)
      values ('b3b3b3b3-0000-0000-0000-000000000003', 'b2b2b2b2-0000-0000-0000-000000000001', 'pickup', 'pickup', 100);
    raise exception 'NOT RAISED';
  exception when check_violation then null; end;
end $$;
rollback;
