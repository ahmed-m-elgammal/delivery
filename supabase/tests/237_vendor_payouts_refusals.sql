-- 0237: the vendor's payouts read names refused food apart from the orders, and
-- always carries the last payout that went out. Runs as the authenticated role;
-- rows are inserted directly, ids use the fe59 prefix. Rolls back.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) values
  ('fe590000-0000-4000-8000-000000000001'),
  ('fe590000-0000-4000-8000-000000000002');
insert into users (id, auth_provider, profile_complete, display_name, email) values
  ('fe590000-0000-4000-8000-000000000001', 'google', true, 'Admin', 'admin59@test.example'),
  ('fe590000-0000-4000-8000-000000000002', 'google', true, 'Vendor Staff', 'staff59@test.example');
insert into user_roles (user_id, role, status) values
  ('fe590000-0000-4000-8000-000000000001', 'admin', 'approved');
insert into vendors (id, type_code, slug, name, status) values
  ('fe591000-0000-4000-8000-00000000000a', 'restaurant', 'p59-a', '{"ar": "أ", "en": "A"}', 'active'),
  ('fe591000-0000-4000-8000-00000000000b', 'restaurant', 'p59-b', '{"ar": "ب", "en": "B"}', 'active');
insert into vendor_staff (vendor_id, user_id, staff_role) values
  ('fe591000-0000-4000-8000-00000000000a', 'fe590000-0000-4000-8000-000000000002', 'owner');

-- 8000 of delivered food, 6500 of refused food Marketak paid for anyway (0024),
-- and one correction
insert into ledger_entries (account_type, account_id, order_id, entry_type, amount) values
  ('vendor', 'fe591000-0000-4000-8000-00000000000a', null, 'vendor_food_due', 8000),
  ('vendor', 'fe591000-0000-4000-8000-00000000000a', null, 'refusal_food_due', 6500),
  ('vendor', 'fe591000-0000-4000-8000-00000000000a', null, 'adjustment', -500);

-- before any payout: the screen is told there is none, rather than left to guess
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fe590000-0000-4000-8000-000000000002"}', false);
select t_assert((vendor_payouts('fe591000-0000-4000-8000-00000000000a') ->> 'balance')::bigint = 14000,
  'food, refused food and the correction make the balance');
select t_assert((vendor_payouts('fe591000-0000-4000-8000-00000000000a') -> 'last_settlement') = 'null'::jsonb,
  'no payout yet answers null');
select t_assert((vendor_payouts('fe591000-0000-4000-8000-00000000000a') ->> 'settled')::bigint = 0,
  'nothing paid out yet');

-- the admin pays 2000 at the end of the day
select set_config('request.jwt.claims', '{"sub":"fe590000-0000-4000-8000-000000000001"}', false);
select admin_settle('vendor', 'fe591000-0000-4000-8000-00000000000a', 2000, 'end of day');

-- the vendor's own read: refused food is its own line, never folded into orders
select set_config('request.jwt.claims', '{"sub":"fe590000-0000-4000-8000-000000000002"}', false);
select t_assert((vendor_payouts('fe591000-0000-4000-8000-00000000000a') ->> 'food')::bigint = 8000,
  'the food total is the delivered orders only');
select t_assert((vendor_payouts('fe591000-0000-4000-8000-00000000000a') ->> 'refusals')::bigint = 6500,
  'refused food is its own line');
select t_assert((vendor_payouts('fe591000-0000-4000-8000-00000000000a') ->> 'adjustments')::bigint = -500,
  'the correction keeps its sign');
select t_assert((vendor_payouts('fe591000-0000-4000-8000-00000000000a') ->> 'settled')::bigint = 2000,
  'settled is positive: the money that went out');
select t_assert((vendor_payouts('fe591000-0000-4000-8000-00000000000a') ->> 'balance')::bigint = 12000,
  'food plus refused food plus the correction less the payout');
select t_assert((vendor_payouts('fe591000-0000-4000-8000-00000000000a') -> 'last_settlement' ->> 'amount')::bigint = 2000,
  'the last payout carries what went out, positive');
select t_assert((vendor_payouts('fe591000-0000-4000-8000-00000000000a') -> 'last_settlement' ->> 'at') is not null,
  'and the day it went out');

-- a page of orders alone still answers what the last payout was: this is the
-- case where the screen used to say no payout had gone out
select t_assert((vendor_payouts('fe591000-0000-4000-8000-00000000000a', 1) -> 'last_settlement' ->> 'amount')::bigint = 2000,
  'a one-row page still answers the last payout');
select t_assert(jsonb_array_length(vendor_payouts('fe591000-0000-4000-8000-00000000000a', 1) -> 'rows') = 1,
  'and the page still holds one row');

-- the admin's balance and the vendor's balance are one number
select set_config('request.jwt.claims', '{"sub":"fe590000-0000-4000-8000-000000000001"}', false);
select t_assert((select (e ->> 'balance')::bigint from jsonb_array_elements(admin_settlement_accounts('vendor')) e
    where e ->> 'account_id' = 'fe591000-0000-4000-8000-00000000000a')
  = (vendor_payouts('fe591000-0000-4000-8000-00000000000a') ->> 'balance')::bigint,
  'the admin settlement screen and the vendor screen read one balance');

-- an account with nothing on it is zero, not an invented figure
select t_assert((vendor_payouts('fe591000-0000-4000-8000-00000000000b') ->> 'balance')::bigint = 0,
  'an empty account is zero');
select t_assert((vendor_payouts('fe591000-0000-4000-8000-00000000000b') ->> 'refusals')::bigint = 0,
  'and has no refused food');
select t_assert((vendor_payouts('fe591000-0000-4000-8000-00000000000b') -> 'last_settlement') = 'null'::jsonb,
  'and no payout');

reset role;
rollback;
