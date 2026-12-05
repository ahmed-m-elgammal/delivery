-- 0091: the customer wipe refuses a rider with a part in flight or cash in hand.
-- Every refusal is checked by state, not by error text alone: the account is
-- exactly as it was, so a refusal cannot have half-run the wipe. The two paths
-- the guard must NOT close are tested too: 0075's active-order rule still fires
-- for a customer, and a customer with nothing open still wipes their account.
-- Runs as the authenticated role. Rolls back. Ids use the fb91 prefix.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

-- 1 a customer with an order open, 2 rider A (also a customer, same phone),
-- 3 a plain customer with nothing open
insert into auth.users (id) values
  ('fb910000-0000-4000-8000-000000000001'), ('fb910000-0000-4000-8000-000000000002'),
  ('fb910000-0000-4000-8000-000000000003');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fb910000-0000-4000-8000-000000000001', 'google', true, 'Customer One', '01000000011'),
  ('fb910000-0000-4000-8000-000000000002', 'google', true, 'Rider A', '01000000012'),
  ('fb910000-0000-4000-8000-000000000003', 'google', true, 'Plain Customer', '01000000013');
insert into user_roles (user_id, role, status) values
  ('fb910000-0000-4000-8000-000000000002', 'rider', 'approved');
-- a platform rider: vendor_id stays null, the case 0053 dispatches on
insert into riders (user_id, is_online) values
  ('fb910000-0000-4000-8000-000000000002', true);

insert into vendors (id, type_code, slug, name, status) values
  ('fb911000-0000-4000-8000-00000000000a', 'restaurant', 'rd91', '{"ar": "أ", "en": "Vendor A"}', 'active');
insert into vendor_branches (id, vendor_id, name, address, phones) values
  ('fb912000-0000-4000-8000-00000000000a', 'fb911000-0000-4000-8000-00000000000a',
   'Main', 'Branch St 1', array['0222222222']);
insert into orders (id, customer_id, address_line, address_phone, items_total,
                    delivery_fee_total, delivery_discount, total_payable) values
  ('fb913000-0000-4000-8000-000000000001', 'fb910000-0000-4000-8000-000000000001',
   '12 Nile St', '01099999999', 15000, 3125, 0, 18125);
-- the one part, assigned to rider A and still in flight
insert into order_parts (id, order_id, vendor_id, branch_id, flow_code, delivery_mode, status_code,
                         items_total, vendor_discount, promo_discount, rider_id, ready_at, is_held, commission_pct) values
  ('fb914000-0000-4000-8000-000000000001', 'fb913000-0000-4000-8000-000000000001',
   'fb911000-0000-4000-8000-00000000000a', 'fb912000-0000-4000-8000-00000000000a',
   'delivery_platform', 'platform_riders', 'ready', 18500, 0, 0,
   'fb910000-0000-4000-8000-000000000002', now(), false, 20);

-- A's money: collected 18500, earned 2500, so 16000 of cash is still in hand
insert into ledger_entries (account_type, account_id, order_id, part_id, entry_type, amount) values
  ('rider', 'fb910000-0000-4000-8000-000000000002', 'fb913000-0000-4000-8000-000000000001',
   'fb914000-0000-4000-8000-000000000001', 'cash_collected', 18500),
  ('rider', 'fb910000-0000-4000-8000-000000000002', 'fb913000-0000-4000-8000-000000000001',
   'fb914000-0000-4000-8000-000000000001', 'rider_earning', -2500);

create or replace function t_act_091(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $f$;
grant execute on function t_act_091(text) to authenticated;

-- ===== rider A holds cash: the customer wipe refuses, and nothing was wiped =====
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fb910000-0000-4000-8000-000000000002"}', false);
select t_assert(t_act_091($q$select delete_my_account()$q$) = 'rider:cash_unsettled',
  'delete_my_account refuses a rider holding cash');
reset role;
select t_assert((select display_name = 'Rider A' and deleted_at is null and profile_complete
                   from users where id = 'fb910000-0000-4000-8000-000000000002'),
  'and not one column of the wipe ran');

-- ===== the cash handed in, the part still in flight =====
insert into settlements (account_type, account_id, amount, note)
  values ('rider', 'fb910000-0000-4000-8000-000000000002', 16000, 'hand in');
insert into ledger_entries (account_type, account_id, entry_type, amount)
  values ('rider', 'fb910000-0000-4000-8000-000000000002', 'settlement', -16000);
select t_assert((select coalesce(sum(amount), 0) from ledger_entries
                  where account_type = 'rider' and account_id = 'fb910000-0000-4000-8000-000000000002') = 0,
  'the balance is zero once the cash is handed in');

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fb910000-0000-4000-8000-000000000002"}', false);
select t_assert(t_act_091($q$select delete_my_account()$q$) = 'rider:active_part',
  'delete_my_account refuses a rider with a part in flight');
reset role;
select t_assert((select display_name = 'Rider A' and deleted_at is null and profile_complete
                   from users where id = 'fb910000-0000-4000-8000-000000000002'),
  'still untouched after the second refusal');

-- ===== the customer whose order is still open: 0075's own rule survives =====
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fb910000-0000-4000-8000-000000000001"}', false);
select t_assert(t_act_091($q$select delete_my_account()$q$) = 'delete_my_account:active_order',
  'the rider checks did not replace 0075''s active-order rule');
reset role;
select t_assert((select display_name = 'Customer One' and deleted_at is null
                   from users where id = 'fb910000-0000-4000-8000-000000000001'),
  'and their profile is untouched');

-- ===== a customer with nothing open: the guard must not close this path =====
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fb910000-0000-4000-8000-000000000003"}', false);
select t_assert(t_act_091($q$select delete_my_account()$q$) = 'ok',
  'a customer with nothing open still wipes their account');
reset role;
select t_assert((select deleted_at is not null and display_name is null and not profile_complete
                   from users where id = 'fb910000-0000-4000-8000-000000000003'),
  'the wipe ran for them');

-- ===== the part delivered and the cash settled: the rider can wipe too =====
update order_parts set status_code = 'delivered'
 where id = 'fb914000-0000-4000-8000-000000000001';
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fb910000-0000-4000-8000-000000000002"}', false);
select t_assert(t_act_091($q$select delete_my_account()$q$) = 'ok',
  'a settled rider with nothing in flight wipes their account');
reset role;
select t_assert((select deleted_at is not null and display_name is null
                   from users where id = 'fb910000-0000-4000-8000-000000000002'),
  'the rider wipe ran once nothing was owed or open');
rollback;
