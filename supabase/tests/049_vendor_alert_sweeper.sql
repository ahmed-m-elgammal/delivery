-- 0056: sweep_vendor_alerts. Overdue waiting parts get one alert, accepted or
-- fresh parts get none, the alert closes when the vendor acts, repeats fire
-- after the repeat interval, and only admins (or the scheduler) may call it.
-- Rolls back. Fixed ids used by no other test; helper dropped at the end.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) values
  ('fd900000-0000-4000-8000-000000000001'),
  ('fd900000-0000-4000-8000-000000000002');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fd900000-0000-4000-8000-000000000001', 'google', true, 'T49 Admin', '01000000491'),
  ('fd900000-0000-4000-8000-000000000002', 'google', true, 'T49 Customer', '01000000492');
insert into user_roles (user_id, role, status) values
  ('fd900000-0000-4000-8000-000000000001', 'admin', 'approved');
insert into vendors (id, type_code, slug, name, status) values
  ('fd910000-0000-4000-8000-00000000000a', 'restaurant', 't49-a', '{"ar": "أ", "en": "A"}', 'active');
insert into vendor_branches (id, vendor_id, name, prep_time_min) values
  ('fd920000-0000-4000-8000-00000000000a', 'fd910000-0000-4000-8000-00000000000a', 'main', 20);
insert into orders (id, customer_id, address_line, address_phone, needs_confirmation_call) values
  ('fd930000-0000-4000-8000-000000000001', 'fd900000-0000-4000-8000-000000000002', 'St 1', '01099999991', false),
  ('fd930000-0000-4000-8000-000000000002', 'fd900000-0000-4000-8000-000000000002', 'St 2', '01099999992', false),
  ('fd930000-0000-4000-8000-000000000003', 'fd900000-0000-4000-8000-000000000002', 'St 3', '01099999993', false);
-- 1 overdue, 2 fresh, 3 overdue but already accepted
insert into order_parts (id, order_id, vendor_id, branch_id, fulfilment, flow_code, status_code, items_total, prep_time_min, created_at, accepted_at) values
  ('fd940000-0000-4000-8000-000000000001', 'fd930000-0000-4000-8000-000000000001', 'fd910000-0000-4000-8000-00000000000a', 'fd920000-0000-4000-8000-00000000000a', 'delivery', 'delivery_platform', 'placed', 5000, 20, now() - interval '1 hour', null),
  ('fd940000-0000-4000-8000-000000000002', 'fd930000-0000-4000-8000-000000000002', 'fd910000-0000-4000-8000-00000000000a', 'fd920000-0000-4000-8000-00000000000a', 'delivery', 'delivery_platform', 'placed', 5000, 20, now(), null),
  ('fd940000-0000-4000-8000-000000000003', 'fd930000-0000-4000-8000-000000000003', 'fd910000-0000-4000-8000-00000000000a', 'fd920000-0000-4000-8000-00000000000a', 'delivery', 'delivery_platform', 'accepted', 5000, 20, now() - interval '1 hour', now() - interval '50 minutes');

create or replace function t_fails_049(p_sql text, p_state text) returns boolean
language plpgsql as $f$
begin
  execute p_sql;
  return false;
exception when others then
  return sqlstate = p_state;
end $f$;
grant execute on function t_fails_049(text, text) to authenticated;

-- a customer is refused
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd900000-0000-4000-8000-000000000002"}', false);
select t_assert(t_fails_049($q$select sweep_vendor_alerts()$q$, '42501'), 'a customer cannot sweep');

-- the admin sweeps
select set_config('request.jwt.claims', '{"sub":"fd900000-0000-4000-8000-000000000001"}', false);
select sweep_vendor_alerts();
select t_assert((select count(*) from alerts where part_id = 'fd940000-0000-4000-8000-000000000001' and resolved_at is null) = 1,
  'the overdue part has one open alert');
select t_assert((select fired_at is not null from alerts where part_id = 'fd940000-0000-4000-8000-000000000001'),
  'and it is fired');
select t_assert((select count(*) from alerts where part_id in ('fd940000-0000-4000-8000-000000000002', 'fd940000-0000-4000-8000-000000000003')) = 0,
  'a fresh part and an accepted part get none');
select sweep_vendor_alerts();
select t_assert((select count(*) from alerts where part_id = 'fd940000-0000-4000-8000-000000000001') = 1,
  'sweeping again does not duplicate it');

-- a repeat: the alert was last fired long ago
reset role;
update alerts set fired_at = now() - interval '1 hour' where part_id = 'fd940000-0000-4000-8000-000000000001';
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd900000-0000-4000-8000-000000000001"}', false);
select sweep_vendor_alerts();
select t_assert((select fired_at > now() - interval '1 minute' from alerts where part_id = 'fd940000-0000-4000-8000-000000000001'),
  'a quiet alert fires again after the repeat interval');

-- the vendor accepts, the alert closes
reset role;
update order_parts set status_code = 'accepted', accepted_at = now() where id = 'fd940000-0000-4000-8000-000000000001';
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fd900000-0000-4000-8000-000000000001"}', false);
select sweep_vendor_alerts();
select t_assert((select resolved_at is not null from alerts where part_id = 'fd940000-0000-4000-8000-000000000001'),
  'accepting closes the alert');

select t_assert(not has_function_privilege('anon', 'sweep_vendor_alerts()', 'execute'), 'anon cannot call it');
select t_assert((select count(*) from pg_indexes where indexname = 'order_parts_branch_status_idx') = 1, 'the board index exists');

reset role;
drop function t_fails_049(text, text);
rollback;
