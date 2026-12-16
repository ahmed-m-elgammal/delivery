-- 0059: admin riders, cash settlement, vendor payouts. Runs as the authenticated
-- role; rows are inserted directly, ids use the fe58 prefix. Rolls back.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) values
  ('fe580000-0000-4000-8000-000000000001'),
  ('fe580000-0000-4000-8000-000000000002'),
  ('fe580000-0000-4000-8000-000000000003'),
  ('fe580000-0000-4000-8000-000000000004'),
  ('fe580000-0000-4000-8000-000000000005');
insert into users (id, auth_provider, profile_complete, display_name, email) values
  ('fe580000-0000-4000-8000-000000000001', 'google', true, 'Admin', 'admin58@test.example'),
  ('fe580000-0000-4000-8000-000000000002', 'google', true, 'Rider One', 'rider58@test.example'),
  ('fe580000-0000-4000-8000-000000000003', 'google', true, 'Vendor Staff', 'staff58@test.example'),
  ('fe580000-0000-4000-8000-000000000004', 'google', true, 'Customer', 'cust58@test.example'),
  ('fe580000-0000-4000-8000-000000000005', 'google', true, 'Requester', 'req58@test.example');
insert into user_roles (user_id, role, status) values
  ('fe580000-0000-4000-8000-000000000001', 'admin', 'approved'),
  ('fe580000-0000-4000-8000-000000000005', 'rider', 'requested');
insert into vendors (id, type_code, slug, name, status) values
  ('fe581000-0000-4000-8000-00000000000a', 'restaurant', 'ms-a', '{"ar": "أ", "en": "A"}', 'active'),
  ('fe581000-0000-4000-8000-00000000000b', 'restaurant', 'ms-b', '{"ar": "ب", "en": "B"}', 'active');
insert into vendor_staff (vendor_id, user_id, staff_role) values
  ('fe581000-0000-4000-8000-00000000000a', 'fe580000-0000-4000-8000-000000000003', 'owner');
insert into orders (id, customer_id, address_line, address_phone, needs_confirmation_call) values
  ('fe583000-0000-4000-8000-000000000001', 'fe580000-0000-4000-8000-000000000004', 'St', '01099999991', false);

-- a customer and anon are refused; helpers are not callable
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fe580000-0000-4000-8000-000000000004"}', false);
select t_assert(t_ms($q$select admin_riders_list()$q$) = 'admin_money:not_admin', 'a customer cannot list riders');
select t_assert(t_ms($q$select admin_settle('vendor', 'fe581000-0000-4000-8000-00000000000a', 100)$q$) = 'admin_money:not_admin',
  'a customer cannot settle');
select t_assert(not has_function_privilege('authenticated', 'money_balance(text, uuid)', 'execute'), 'helpers are internal');
select t_assert(not has_function_privilege('authenticated', 'money_make_rider(uuid, uuid, uuid, text)', 'execute'), 'make_rider is internal');
select t_assert(not has_function_privilege('anon', 'admin_settle(text, uuid, bigint, text)', 'execute'), 'anon cannot settle');

-- admin: create a rider from an email, link to a vendor
select set_config('request.jwt.claims', '{"sub":"fe580000-0000-4000-8000-000000000001"}', false);
select t_assert(t_ms($q$select admin_create_rider('nobody@test.example')$q$) = 'admin_money:user_not_found', 'unknown email refused');
select t_assert(t_ms($q$select admin_create_rider('bad')$q$) = 'admin_money:invalid_email', 'bad email refused');
select t_assert(t_ms($q$select admin_create_rider('rider58@test.example', 'fe581000-0000-4000-8000-0000000000ff')$q$) = 'admin_money:vendor_not_found',
  'unknown vendor refused');
select t_assert(admin_create_rider(' Rider58@Test.example ') = 'fe580000-0000-4000-8000-000000000002', 'create is case and space tolerant');
select t_assert(admin_create_rider('rider58@test.example') = 'fe580000-0000-4000-8000-000000000002', 'creating twice is harmless');
reset role;
select t_assert((select status from user_roles where user_id = 'fe580000-0000-4000-8000-000000000002' and role = 'rider') = 'approved',
  'the rider role is approved');
select t_assert((select count(*) from riders where user_id = 'fe580000-0000-4000-8000-000000000002') = 1, 'one riders row');
-- driver mode request: approve, revoke
select t_assert((select (e ->> 'status') from jsonb_array_elements(admin_riders_list()) e
  where e ->> 'user_id' = 'fe580000-0000-4000-8000-000000000005') = 'requested', 'the request shows as requested');
select t_assert(t_ms($q$select admin_decide_rider(
    'fe580000-0000-4000-8000-000000000005', 'maybe',
    (select decision_revision from user_roles
      where user_id = 'fe580000-0000-4000-8000-000000000005' and role = 'rider'))$q$)
  = 'admin_money:invalid_decision',
  'unknown decision refused');
select admin_decide_rider('fe580000-0000-4000-8000-000000000005', 'approve',
  (select decision_revision from user_roles
    where user_id = 'fe580000-0000-4000-8000-000000000005' and role = 'rider'));
reset role;
select t_assert((select status from user_roles where user_id = 'fe580000-0000-4000-8000-000000000005' and role = 'rider') = 'approved',
  'approve sets the role approved');
select t_assert(exists (select 1 from riders where user_id = 'fe580000-0000-4000-8000-000000000005'), 'approve creates the riders row');
update riders set is_online = true where user_id = 'fe580000-0000-4000-8000-000000000005';
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fe580000-0000-4000-8000-000000000001"}', false);
select admin_decide_rider('fe580000-0000-4000-8000-000000000005', 'revoke',
  (select decision_revision from user_roles
    where user_id = 'fe580000-0000-4000-8000-000000000005' and role = 'rider'));
reset role;
select t_assert((select status from user_roles where user_id = 'fe580000-0000-4000-8000-000000000005' and role = 'rider') = 'revoked',
  'revoke sets the role revoked');
select t_assert(not (select is_online from riders where user_id = 'fe580000-0000-4000-8000-000000000005'),
  'revoke takes the rider offline');

-- ledger: rider owes 10000 - 1500, vendor is owed 8000
insert into ledger_entries (account_type, account_id, order_id, entry_type, amount) values
  ('rider', 'fe580000-0000-4000-8000-000000000002', 'fe583000-0000-4000-8000-000000000001', 'cash_collected', 10000),
  ('rider', 'fe580000-0000-4000-8000-000000000002', 'fe583000-0000-4000-8000-000000000001', 'rider_earning', -1500),
  ('vendor', 'fe581000-0000-4000-8000-00000000000a', 'fe583000-0000-4000-8000-000000000001', 'vendor_food_due', 8000),
  ('vendor', 'fe581000-0000-4000-8000-00000000000a', null, 'adjustment', -500);

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fe580000-0000-4000-8000-000000000001"}', false);
select t_assert((select (e ->> 'balance')::bigint from jsonb_array_elements(admin_settlement_accounts('rider')) e
  where e ->> 'account_id' = 'fe580000-0000-4000-8000-000000000002') = 8500, 'rider balance is cash minus earning');
select t_assert((select (e ->> 'balance')::bigint from jsonb_array_elements(admin_settlement_accounts('vendor')) e
  where e ->> 'account_id' = 'fe581000-0000-4000-8000-00000000000a') = 7500, 'vendor balance includes the adjustment');
select t_assert(t_ms($q$select admin_settlement_accounts('customer')$q$) = 'admin_money:invalid_type', 'only rider and vendor accounts');
select t_assert(t_ms($q$select admin_settle('rider', 'fe580000-0000-4000-8000-000000000002', 0)$q$) = 'admin_money:invalid_amount', 'zero refused');
select t_assert(t_ms($q$select admin_settle('rider', 'fe580000-0000-4000-8000-000000000002', -5)$q$) = 'admin_money:invalid_amount', 'negative refused');
select t_assert(t_ms($q$select admin_settle('rider', 'fe580000-0000-4000-8000-000000000002', 8501)$q$) = 'admin_money:exceeds_balance',
  'more than the balance refused');
select t_assert(t_ms($q$select admin_settle('vendor', 'fe581000-0000-4000-8000-0000000000ff', 100)$q$) = 'admin_money:no_account', 'unknown account refused');
select t_assert(t_ms($q$select admin_settle('customer', 'fe580000-0000-4000-8000-000000000004', 100)$q$) = 'admin_money:invalid_type', 'customer account refused');

select admin_settle('rider', 'fe580000-0000-4000-8000-000000000002', 5000, 'cash handed over');
select t_assert((admin_ledger_statement('rider', 'fe580000-0000-4000-8000-000000000002') ->> 'balance')::bigint = 3500, 'balance drops by the settlement');
select t_assert(t_ms($q$select admin_settle('rider', 'fe580000-0000-4000-8000-000000000002', 3501)$q$) = 'admin_money:exceeds_balance',
  'the second settlement sees the new balance');
select admin_settle('rider', 'fe580000-0000-4000-8000-000000000002', 3500);
select t_assert((admin_ledger_statement('rider', 'fe580000-0000-4000-8000-000000000002') ->> 'balance')::bigint = 0, 'settled to zero');
select t_assert(t_ms($q$select admin_settle('rider', 'fe580000-0000-4000-8000-000000000002', 1)$q$) = 'admin_money:exceeds_balance',
  'nothing left to settle');
reset role;
select t_assert((select count(*) from settlements where account_id = 'fe580000-0000-4000-8000-000000000002') = 2, 'two settlement rows');
select t_assert((select sum(amount) from ledger_entries where account_id = 'fe580000-0000-4000-8000-000000000002' and entry_type = 'settlement') = -8500,
  'settlement entries are negative and match');
select t_assert((select count(*) from ledger_entries where settlement_id is not null and account_id = 'fe580000-0000-4000-8000-000000000002') = 2,
  'each entry points at its settlement');

-- order_code is not executable by a client (0134): read the code as the owner
create temp table t_payout_code as
  select order_code('fe583000-0000-4000-8000-000000000001') as c;
grant select on t_payout_code to authenticated;

-- statement paging: newest first, keyed by id
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fe580000-0000-4000-8000-000000000001"}', false);
select t_assert(jsonb_array_length(admin_ledger_statement('rider', 'fe580000-0000-4000-8000-000000000002', 2) -> 'rows') = 2, 'limit applies');
select t_assert((select (admin_ledger_statement('rider', 'fe580000-0000-4000-8000-000000000002', 2) -> 'rows' -> 0 ->> 'entry_type')) = 'settlement',
  'newest row first');
select t_assert(jsonb_array_length(admin_ledger_statement('rider', 'fe580000-0000-4000-8000-000000000002', 10,
  (admin_ledger_statement('rider', 'fe580000-0000-4000-8000-000000000002', 2) -> 'rows' -> 1 ->> 'id')::bigint) -> 'rows') = 2,
  'the next page starts after the last row seen');

-- vendor payouts: own vendor and admin only
select admin_settle('vendor', 'fe581000-0000-4000-8000-00000000000a', 2000);
select t_assert((vendor_payouts('fe581000-0000-4000-8000-00000000000a') ->> 'balance')::bigint = 5500, 'admin sees the vendor balance');
select set_config('request.jwt.claims', '{"sub":"fe580000-0000-4000-8000-000000000003"}', false);
select t_assert((vendor_payouts('fe581000-0000-4000-8000-00000000000a') ->> 'food')::bigint = 8000, 'food total');
select t_assert((vendor_payouts('fe581000-0000-4000-8000-00000000000a') ->> 'adjustments')::bigint = -500, 'adjustments');
select t_assert((vendor_payouts('fe581000-0000-4000-8000-00000000000a') ->> 'settled')::bigint = 2000, 'settled is positive');
select t_assert((vendor_payouts('fe581000-0000-4000-8000-00000000000a') ->> 'balance')::bigint = 5500, 'food + adjustments - settled');
select t_assert((vendor_payouts('fe581000-0000-4000-8000-00000000000a') -> 'rows' -> 2 ->> 'order_code') = (select c from t_payout_code),
  'rows carry the order code');
select t_assert(t_ms($q$select vendor_payouts('fe581000-0000-4000-8000-00000000000b')$q$) = 'admin_money:not_your_vendor', 'another vendor refused');
select t_assert(t_ms($q$select admin_settle('vendor', 'fe581000-0000-4000-8000-00000000000a', 1)$q$) = 'admin_money:not_admin', 'staff cannot settle');
select t_assert(t_ms($q$select admin_ledger_statement('vendor', 'fe581000-0000-4000-8000-00000000000a')$q$) = 'admin_money:not_admin', 'staff cannot read the admin statement');

-- the no-op block lives here, after the settlement assertions: it leaves rider
-- …0002 linked to a vendor, and admin_settlement_accounts only lists riders
-- with no vendor, so the settlement above needs the rider unlinked exactly
-- as the unlink earlier left it
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fe580000-0000-4000-8000-000000000001"}', false);
select admin_link_rider('fe580000-0000-4000-8000-000000000002', 'fe581000-0000-4000-8000-00000000000a');
select admin_link_rider('fe580000-0000-4000-8000-000000000002', 'fe581000-0000-4000-8000-00000000000b');
reset role;
select t_assert((select count(*) from vendor_riders where rider_id = 'fe580000-0000-4000-8000-000000000002') = 1, 'a rider has one vendor link');
select t_assert((select vendor_id from riders where user_id = 'fe580000-0000-4000-8000-000000000002') = 'fe581000-0000-4000-8000-00000000000b',
  'riders.vendor_id follows the link');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fe580000-0000-4000-8000-000000000001"}', false);
select admin_link_rider('fe580000-0000-4000-8000-000000000002', null);
select t_assert(t_ms($q$select admin_link_rider('fe580000-0000-4000-8000-000000000004', null)$q$) = 'admin_money:not_a_rider',
  'a non-rider cannot be linked');

-- 0210: every link, relink and unlink is on the trail, and a refused one is not
select t_assert((select count(*) from audit_log
                  where action = 'admin_link_rider'
                    and row_id = 'fe580000-0000-4000-8000-000000000002'
                    and actor_id = 'fe580000-0000-4000-8000-000000000001') = 3,
  'the link, the relink and the unlink are each one audit row naming the admin');
select t_assert((select diff ->> 'vendor_id' from audit_log
                  where action = 'admin_link_rider'
                    and row_id = 'fe580000-0000-4000-8000-000000000002'
                  order by id desc limit 1) is null,
  'the unlink records that there is no vendor now');
select t_assert((select count(*) from audit_log
                  where action = 'admin_link_rider'
                    and row_id = 'fe580000-0000-4000-8000-000000000004') = 0,
  'a refused link writes no row');

-- the same link twice is one change, not two. A dashboard that sends the
-- current vendor back, or a double click, must not put a second identical row
-- on the trail: one change reading as two is worse than no trail.
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fe580000-0000-4000-8000-000000000001"}', false);
select admin_link_rider('fe580000-0000-4000-8000-000000000002', 'fe581000-0000-4000-8000-00000000000b');
select admin_link_rider('fe580000-0000-4000-8000-000000000002', 'fe581000-0000-4000-8000-00000000000b');
reset role;
select t_assert((select count(*) from audit_log
                  where action = 'admin_link_rider'
                    and row_id = 'fe580000-0000-4000-8000-000000000002') = 4,
  'linking again to the vendor the rider is already on writes no row');
select t_assert((select count(*) from vendor_riders where rider_id = 'fe580000-0000-4000-8000-000000000002') = 1,
  'and the no-op left exactly one vendor link');

reset role;
rollback;
