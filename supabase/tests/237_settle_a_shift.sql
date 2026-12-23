-- 237: a settlement closes the shift it names.
--
-- The hole this file holds shut: 0188 gave a shift its own figures and said the
-- period is what the cash is handed in against, but a settlement (0059) was
-- recorded against the all-time balance with no shift on it, so nothing tied
-- the hand-in to a day. The seven things asserted here:
--   1. settling a shift records the shift on the settlement and moves the
--      shift's own net, not the balance behind it;
--   2. one shift takes one settlement: a second tap is refused by the row;
--   3. a running period is refused (its figures are still moving) and a period
--      that came to zero is refused (there is nothing to record);
--   4. a period the company owes on pays out through the same door, with the
--      method 0103 asks for, and the settlement row is negative like a payout;
--   5. the admin's list carries the open shift and its figures, so the screen
--      settles the shift it is looking at;
--   6. the rider reads the settlement on the shift itself;
--   7. what must not break: a settle with no shift, a partial one, and the
--      ledger rows both of them leave.
--
-- Runs as the authenticated role. Rolls back. Ids use the fe237 prefix.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

-- 1 admin, 2 rider A, 3 rider B
insert into auth.users (id) values
  ('fe237000-0000-4000-8000-000000000001'), ('fe237000-0000-4000-8000-000000000002'),
  ('fe237000-0000-4000-8000-000000000003');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fe237000-0000-4000-8000-000000000001', 'google', true, 'Shift Admin', '01123700001'),
  ('fe237000-0000-4000-8000-000000000002', 'google', true, 'Shift Rider A', '01123700002'),
  ('fe237000-0000-4000-8000-000000000003', 'google', true, 'Shift Rider B', '01123700003');
insert into user_roles (user_id, role, status) values
  ('fe237000-0000-4000-8000-000000000001', 'admin', 'approved'),
  ('fe237000-0000-4000-8000-000000000002', 'rider', 'approved'),
  ('fe237000-0000-4000-8000-000000000003', 'rider', 'approved');
insert into riders (user_id) values
  ('fe237000-0000-4000-8000-000000000002'), ('fe237000-0000-4000-8000-000000000003');

-- one order to point the ledger rows at; the delivery itself is not what this
-- file is about, so the rows are written directly rather than walked
insert into orders (id, customer_id, address_line, address_phone, items_total,
                    delivery_fee_total, delivery_discount, total_payable) values
  ('fe23730a-0000-4000-8000-000000000001', 'fe237000-0000-4000-8000-000000000002',
   '12 Nile St', '01123700002', 20000, 5000, 0, 25000),
  ('fe23730a-0000-4000-8000-000000000002', 'fe237000-0000-4000-8000-000000000003',
   '14 Nile St', '01123700003', 1000, 6000, 0, 7000);

-- rider A: one closed period with 200 collected and 50 earned in it, and 30 of
-- cash from the day before, so the balance and the shift are two numbers
insert into shifts (id, rider_id, started_at, ended_at) values
  ('fe237400-0000-4000-8000-000000000001', 'fe237000-0000-4000-8000-000000000002',
   now() - interval '4 hours', now() - interval '1 hour');
insert into ledger_entries (account_type, account_id, order_id, entry_type, amount, created_at) values
  ('rider', 'fe237000-0000-4000-8000-000000000002', 'fe23730a-0000-4000-8000-000000000001',
   'cash_collected', 20000, now() - interval '3 hours'),
  ('rider', 'fe237000-0000-4000-8000-000000000002', 'fe23730a-0000-4000-8000-000000000001',
   'rider_earning', -5000, now() - interval '3 hours'),
  ('rider', 'fe237000-0000-4000-8000-000000000002', null,
   'cash_collected', 3000, now() - interval '2 days');

-- rider B: one closed period the company owes on (collected 10, earned 60)
insert into shifts (id, rider_id, started_at, ended_at) values
  ('fe237400-0000-4000-8000-000000000002', 'fe237000-0000-4000-8000-000000000003',
   now() - interval '6 hours', now() - interval '2 hours');
insert into ledger_entries (account_type, account_id, order_id, entry_type, amount, created_at) values
  ('rider', 'fe237000-0000-4000-8000-000000000003', 'fe23730a-0000-4000-8000-000000000002',
   'cash_collected', 1000, now() - interval '5 hours'),
  ('rider', 'fe237000-0000-4000-8000-000000000003', 'fe23730a-0000-4000-8000-000000000002',
   'rider_earning', -6000, now() - interval '5 hours');

-- a closed period with nothing in it, and rider B's running one
insert into shifts (id, rider_id, started_at, ended_at) values
  ('fe237400-0000-4000-8000-000000000003', 'fe237000-0000-4000-8000-000000000003',
   now() - interval '2 days', now() - interval '2 days' + interval '1 hour');
insert into shifts (id, rider_id, started_at) values
  ('fe237400-0000-4000-8000-000000000004', 'fe237000-0000-4000-8000-000000000002',
   now() - interval '30 minutes');

-- the caller: an admin, then the two riders
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fe237000-0000-4000-8000-000000000002"}', false);
select t_assert(t_ms($q$select admin_settle_shift('fe237400-0000-4000-8000-000000000001')$q$)
  = 'admin_money:not_admin', 'a rider cannot settle his own shift');
select t_assert(not has_function_privilege('authenticated', 'shift_money(uuid)', 'execute'),
  'the figures helper stays internal');
select t_assert(not has_function_privilege('anon', 'admin_settle_shift(uuid, text, text)', 'execute'),
  'anon cannot settle a shift');

select set_config('request.jwt.claims', '{"sub":"fe237000-0000-4000-8000-000000000001"}', false);

-- 1: the shift settles at its own net, and the settlement names the shift
select t_assert((admin_settle_shift('fe237400-0000-4000-8000-000000000001') ->> 'amount')::bigint = 15000,
  'the amount is the shift net: 200 collected less 50 earned');
select t_assert(t_ms($q$select admin_settle_shift('fe237400-0000-4000-8000-000000000001')$q$)
  = 'admin_money:shift_settled', 'one shift takes one settlement');
select t_assert(t_ms($q$select admin_settle_shift('fe237400-0000-4000-8000-00000000ffff')$q$)
  = 'admin_money:no_shift', 'an id that is no shift is refused');

reset role;
select t_assert((select shift_id from settlements
                  where account_id = 'fe237000-0000-4000-8000-000000000002') = 'fe237400-0000-4000-8000-000000000001',
  'the settlement records the shift it closed');
select t_assert((select amount from settlements
                  where account_id = 'fe237000-0000-4000-8000-000000000002') = 15000,
  'the row holds the shift net, positive: cash came in');
select t_assert((select method from settlements
                  where account_id = 'fe237000-0000-4000-8000-000000000002') = 'cash',
  'a hand-in is cash unless the admin says otherwise');
select t_assert((select count(*) from ledger_entries
                  where account_id = 'fe237000-0000-4000-8000-000000000002'
                    and entry_type = 'settlement' and amount = -15000) = 1,
  'one settlement entry, negative, for the shift net');
select t_assert(money_balance('rider', 'fe237000-0000-4000-8000-000000000002') = 3000,
  'the balance is what the shift did not touch: the older 30');
select t_assert((select count(*) from audit_log
                  where action = 'admin_settle_shift'
                    and row_id = (select id::text from settlements
                                   where account_id = 'fe237000-0000-4000-8000-000000000002')) = 1,
  'the hand-in leaves its audit row, naming the shift');

-- 6: the rider reads the settlement on the shift
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fe237000-0000-4000-8000-000000000002"}', false);
select t_assert((rider_shift_summary('fe237400-0000-4000-8000-000000000001') ->> 'settled_amount')::bigint = 15000,
  'the rider sees the amount his shift settled at');
select t_assert((rider_shift_summary('fe237400-0000-4000-8000-000000000001') ->> 'settled_at') is not null,
  'and when it settled');
select t_assert((rider_shift_summary('fe237400-0000-4000-8000-000000000001') ->> 'net')::bigint = 15000,
  'the shift still carries the figures it was settled at');
select t_assert((rider_shift_summary('fe237400-0000-4000-8000-000000000004') ->> 'settlement_id') is null,
  'a running shift has no settlement to show');

-- 5: the admin's list carries the shift waiting to be settled
select set_config('request.jwt.claims', '{"sub":"fe237000-0000-4000-8000-000000000001"}', false);
select t_assert((select (e -> 'shift' ->> 'id')
                   from jsonb_array_elements(admin_settlement_accounts('rider')) e
                  where e ->> 'account_id' = 'fe237000-0000-4000-8000-000000000003')
  = 'fe237400-0000-4000-8000-000000000002', 'the closed, unsettled shift rides on the rider row');
select t_assert((select (e -> 'shift' ->> 'ended_at') is not null
                   from jsonb_array_elements(admin_settlement_accounts('rider')) e
                  where e ->> 'account_id' = 'fe237000-0000-4000-8000-000000000003'),
  'with the time it ended');
select t_assert((select (e -> 'shift' ->> 'net')::bigint
                   from jsonb_array_elements(admin_settlement_accounts('rider')) e
                  where e ->> 'account_id' = 'fe237000-0000-4000-8000-000000000003') = -5000,
  'and the figures the settle will record');
select t_assert((select (e -> 'shift')
                   from jsonb_array_elements(admin_settlement_accounts('rider')) e
                  where e ->> 'account_id' = 'fe237000-0000-4000-8000-000000000002') = 'null'::jsonb,
  'a rider whose closed shift is settled offers nothing: the running one is not it');
select t_assert((select (e ->> 'balance')::bigint
                   from jsonb_array_elements(admin_settlement_accounts('rider')) e
                  where e ->> 'account_id' = 'fe237000-0000-4000-8000-000000000002') = 3000,
  'the row balance is still the all-time one');

-- 3: a running period, and a period that came to nothing
select t_assert(t_ms($q$select admin_settle_shift('fe237400-0000-4000-8000-000000000004')$q$)
  = 'admin_money:shift_open', 'a shift that is still running cannot be settled');
select t_assert(t_ms($q$select admin_settle_shift('fe237400-0000-4000-8000-000000000003')$q$)
  = 'admin_money:nothing_to_settle', 'a period that came to zero has nothing to record');

-- 4: the other direction, through the same door
select t_assert((admin_settle_shift('fe237400-0000-4000-8000-000000000002', 'wallet') ->> 'direction') = 'out',
  'a period the company owes on pays out');
select t_assert(t_ms($q$select admin_settle_shift('fe237400-0000-4000-8000-000000000002', 'bank')$q$)
  = 'admin_money:shift_settled', 'the refusal is the settlement, not the method');
reset role;
select t_assert((select amount from settlements
                  where account_id = 'fe237000-0000-4000-8000-000000000003') = -5000,
  'a payout row is negative, as 0103 writes it');
select t_assert((select method from settlements
                  where account_id = 'fe237000-0000-4000-8000-000000000003') = 'wallet',
  'and carries the method the admin named');
select t_assert(money_balance('rider', 'fe237000-0000-4000-8000-000000000003') = 0,
  'the payout walks the balance back to zero');

-- 7: what must not break - a settle with no shift, and a partial one
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fe237000-0000-4000-8000-000000000001"}', false);
select admin_settle('rider', 'fe237000-0000-4000-8000-000000000002', 1000, 'part of the older cash');
select t_assert((select (e ->> 'balance')::bigint
                   from jsonb_array_elements(admin_settlement_accounts('rider')) e
                  where e ->> 'account_id' = 'fe237000-0000-4000-8000-000000000002') = 2000,
  'a settle against the balance still works and leaves the rest');
reset role;
select t_assert((select count(*) from settlements
                  where account_id = 'fe237000-0000-4000-8000-000000000002' and shift_id is null) = 1,
  'the partial settle is a settlement with no shift, which is allowed');
select t_assert((select count(*) from ledger_entries
                  where account_id = 'fe237000-0000-4000-8000-000000000002'
                    and entry_type = 'settlement') = 2,
  'two settlement entries, one per settlement row');

reset role;
rollback;
