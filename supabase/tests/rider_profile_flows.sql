-- Rider profile flows: the gaps 090 leaves. Runs as the authenticated role.
-- Rolls back. Ids use the fb92 prefix. Checked by state, not by error text only.
--
-- Covers: no_rider_row in both directions, going offline once the part is
-- finished, active_part vs no_rider_row precedence on the offline path, a
-- second deletion request.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

-- 1 customer, 2 approved rider with NO riders row, 3 same plus a part in
-- flight, 4 online rider whose part will finish, 5 rider with nothing owed.
insert into auth.users (id) values
  ('fb920000-0000-4000-8000-000000000001'), ('fb920000-0000-4000-8000-000000000002'),
  ('fb920000-0000-4000-8000-000000000003'), ('fb920000-0000-4000-8000-000000000004'),
  ('fb920000-0000-4000-8000-000000000005');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fb920000-0000-4000-8000-000000000001', 'google', true, 'Customer', '01000000011'),
  ('fb920000-0000-4000-8000-000000000002', 'google', true, 'No Row', '01000000012'),
  ('fb920000-0000-4000-8000-000000000003', 'google', true, 'No Row Busy', '01000000013'),
  ('fb920000-0000-4000-8000-000000000004', 'google', true, 'Finisher', '01000000014'),
  ('fb920000-0000-4000-8000-000000000005', 'google', true, 'Clean', '01000000015');
insert into user_roles (user_id, role, status) values
  ('fb920000-0000-4000-8000-000000000002', 'rider', 'approved'),
  ('fb920000-0000-4000-8000-000000000003', 'rider', 'approved'),
  ('fb920000-0000-4000-8000-000000000004', 'rider', 'approved'),
  ('fb920000-0000-4000-8000-000000000005', 'rider', 'approved');
-- riders rows for 4 and 5 only. 2 and 3 have none on purpose.
insert into riders (user_id, is_online) values
  ('fb920000-0000-4000-8000-000000000004', true),
  ('fb920000-0000-4000-8000-000000000005', true);

insert into vendors (id, type_code, slug, name, status) values
  ('fb921000-0000-4000-8000-00000000000a', 'restaurant', 'rd92', '{"ar": "أ", "en": "Vendor"}', 'active');
insert into vendor_branches (id, vendor_id, name, address, phones) values
  ('fb922000-0000-4000-8000-00000000000a', 'fb921000-0000-4000-8000-00000000000a',
   'Main', 'Branch St 1', array['0222222222']);
insert into orders (id, customer_id, address_line, address_phone, items_total,
                    delivery_fee_total, delivery_discount, total_payable) values
  ('fb923000-0000-4000-8000-000000000001', 'fb920000-0000-4000-8000-000000000001',
   '12 Nile St', '01099999999', 15000, 3125, 0, 18125);
-- part 1: in flight for rider 3 (no riders row). part 2: in flight for rider 4.
insert into order_parts (id, order_id, vendor_id, branch_id, flow_code, delivery_mode, status_code,
                         items_total, vendor_discount, promo_discount, rider_id, ready_at, is_held, commission_pct) values
  ('fb924000-0000-4000-8000-000000000001', 'fb923000-0000-4000-8000-000000000001',
   'fb921000-0000-4000-8000-00000000000a', 'fb922000-0000-4000-8000-00000000000a',
   'delivery_platform', 'platform_riders', 'ready', 9000, 0, 0,
   'fb920000-0000-4000-8000-000000000003', now(), false, 20),
  ('fb924000-0000-4000-8000-000000000002', 'fb923000-0000-4000-8000-000000000001',
   'fb921000-0000-4000-8000-00000000000a', 'fb922000-0000-4000-8000-00000000000a',
   'delivery_platform', 'platform_riders', 'ready', 9500, 0, 0,
   'fb920000-0000-4000-8000-000000000004', now(), false, 20);

create or replace function t_act_rpf(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $f$;
grant execute on function t_act_rpf(text) to authenticated;

-- ===== no_rider_row, both directions =====
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fb920000-0000-4000-8000-000000000002"}', false);
select t_assert(t_act_rpf($q$select set_rider_online(true)$q$) = 'rider:no_rider_row',
  'coming online without a riders row is refused with no_rider_row');
select t_assert(t_act_rpf($q$select set_rider_online(false)$q$) = 'rider:no_rider_row',
  'going offline without a riders row is refused with no_rider_row');
reset role;
select t_assert(not exists (select 1 from riders where user_id = 'fb920000-0000-4000-8000-000000000002'),
  'a refused call does not create a riders row');

-- ===== precedence on the offline path: active_part is checked first =====
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fb920000-0000-4000-8000-000000000003"}', false);
select t_assert(t_act_rpf($q$select set_rider_online(false)$q$) = 'rider:active_part',
  'no riders row AND a part in flight: offline reports active_part, not no_rider_row');
select t_assert(t_act_rpf($q$select set_rider_online(true)$q$) = 'rider:no_rider_row',
  'the same rider coming online reports no_rider_row, active_part is only an offline rule');

-- ===== going offline after the part finishes =====
select set_config('request.jwt.claims', '{"sub":"fb920000-0000-4000-8000-000000000004"}', false);
select t_assert(t_act_rpf($q$select set_rider_online(false)$q$) = 'rider:active_part',
  'with the part still in flight the rider stays online');
reset role;
select t_assert((select is_online from riders where user_id = 'fb920000-0000-4000-8000-000000000004'),
  'the refusal left the flag online');
update order_parts set status_code = 'delivered' where id = 'fb924000-0000-4000-8000-000000000002';
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fb920000-0000-4000-8000-000000000004"}', false);
select t_assert(t_act_rpf($q$select set_rider_online(false)$q$) = 'ok',
  'once the part is terminal the same call is accepted');
reset role;
select t_assert(not (select is_online from riders where user_id = 'fb920000-0000-4000-8000-000000000004'),
  'and the flag is now offline');

-- ===== a second deletion request changes nothing =====
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fb920000-0000-4000-8000-000000000005"}', false);
create temp table dr_first as select request_my_account_deletion() as at;
grant select on dr_first to authenticated;
select t_assert(t_act_rpf($q$select request_my_account_deletion()$q$) = 'ok',
  'asking twice is not an error');
select t_assert((select request_my_account_deletion()) = (select at from dr_first),
  'the second call returns the first timestamp and does not move it');
reset role;
select t_assert((select deletion_requested_at from users where id = 'fb920000-0000-4000-8000-000000000005')
                = (select at from dr_first),
  'the stored timestamp is still the first one');

rollback;
