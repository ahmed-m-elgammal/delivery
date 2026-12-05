-- 0103: the other direction. An admin records money going out to a rider the
-- company owes, and the method it went by.
--
-- Cases, in the order an admin meets them:
--   1. refusals that are about the call, not the balance: an amount that is not
--      positive, a method that is not cash or wallet, an account that is not a
--      rider, a caller who is not an admin.
--   2. refusals that are about the balance: a rider who holds cash cannot be
--      paid (nothing_owed), and neither can a rider the company owes once the
--      payout goes past what is owed (exceeds_balance). Each direction is the
--      other's guard.
--   3. a payout walks the balance and the cash in hand back to zero together.
--      The settlements row is negative, the ledger entry is its negation, and
--      the method is on the row.
--   4. a partial payout, then the rest, then a hand-in on a later order: the two
--      directions share one balance and neither locks the other out.
--   5. rider_statement keeps handed_in and paid_out as two positive figures.
--
-- Runs as the authenticated role. Rolls back. Ids use the fe03 prefix.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) values
  ('fe030000-0000-4000-8000-000000000001'),
  ('fe030000-0000-4000-8000-000000000002'),
  ('fe030000-0000-4000-8000-000000000003'),
  ('fe030000-0000-4000-8000-000000000004');
insert into users (id, auth_provider, profile_complete, display_name, email) values
  ('fe030000-0000-4000-8000-000000000001', 'google', true, 'Admin 03', 'admin03@test.example'),
  ('fe030000-0000-4000-8000-000000000002', 'google', true, 'Owed Rider', 'owed03@test.example'),
  ('fe030000-0000-4000-8000-000000000003', 'google', true, 'Cash Rider', 'cash03@test.example'),
  ('fe030000-0000-4000-8000-000000000004', 'google', true, 'Customer 03', 'cust03@test.example');
insert into user_roles (user_id, role, status) values
  ('fe030000-0000-4000-8000-000000000001', 'admin', 'approved'),
  ('fe030000-0000-4000-8000-000000000002', 'rider', 'approved'),
  ('fe030000-0000-4000-8000-000000000003', 'rider', 'approved');
insert into riders (user_id) values
  ('fe030000-0000-4000-8000-000000000002'),
  ('fe030000-0000-4000-8000-000000000003');

-- the company owes one rider his cut, and the other holds 8500 of the
-- company's cash
insert into ledger_entries (account_type, account_id, entry_type, amount, created_by) values
  ('rider', 'fe030000-0000-4000-8000-000000000002', 'rider_earning', -2000,
   'fe030000-0000-4000-8000-000000000001'),
  ('rider', 'fe030000-0000-4000-8000-000000000003', 'cash_collected', 10000,
   'fe030000-0000-4000-8000-000000000001'),
  ('rider', 'fe030000-0000-4000-8000-000000000003', 'rider_earning', -1500,
   'fe030000-0000-4000-8000-000000000001');

-- 1. the caller has to be an admin, and the call has to be one a payout can take
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fe030000-0000-4000-8000-000000000004"}', false);
select t_assert(t_ms($q$select admin_payout('fe030000-0000-4000-8000-000000000002', 2000, 'cash')$q$)
  = 'admin_money:not_admin', 'a customer cannot pay a rider');
select set_config('request.jwt.claims', '{"sub":"fe030000-0000-4000-8000-000000000001"}', false);
select t_assert(t_ms($q$select admin_payout('fe030000-0000-4000-8000-000000000002', 0, 'cash')$q$)
  = 'admin_money:invalid_amount', 'a payout of zero is refused');
select t_assert(t_ms($q$select admin_payout('fe030000-0000-4000-8000-000000000002', -5, 'cash')$q$)
  = 'admin_money:invalid_amount', 'a negative amount is refused: the direction is the function, not the sign');
select t_assert(t_ms($q$select admin_payout('fe030000-0000-4000-8000-000000000002', 100, 'bank')$q$)
  = 'admin_money:invalid_method', 'a method that is neither cash nor wallet is refused');
select t_assert(t_ms($q$select admin_payout('fe030000-0000-4000-8000-000000000002', 100, null)$q$)
  = 'admin_money:invalid_method', 'a payout with no method is refused');
select t_assert(t_ms($q$select admin_payout('fe030000-0000-4000-8000-000000000004', 100, 'cash')$q$)
  = 'admin_money:not_a_rider', 'an account that is not a rider is refused');

-- 2. the balance decides: money in hand cannot be paid out, and a payout cannot
--    go past what is owed
select t_assert(t_ms($q$select admin_payout('fe030000-0000-4000-8000-000000000003', 100, 'cash')$q$)
  = 'admin_money:nothing_owed', 'a rider holding the company''s cash cannot be paid');
select t_assert(t_ms($q$select admin_payout('fe030000-0000-4000-8000-000000000002', 2001, 'cash')$q$)
  = 'admin_money:exceeds_balance', 'a payout of one piaster more than is owed is refused');

-- 3. the payout itself, and what it writes
select t_assert(t_ms($q$select admin_payout('fe030000-0000-4000-8000-000000000002', 1500, 'cash', 'first half')$q$) = 'ok',
  'a payout inside what is owed is accepted');
reset role;
select t_assert((select count(*) from settlements
                  where account_id = 'fe030000-0000-4000-8000-000000000002') = 1, 'one settlement row');
select t_assert((select amount from settlements
                  where account_id = 'fe030000-0000-4000-8000-000000000002') = -1500,
  'the settlement row is negative: money out');
select t_assert((select method from settlements
                  where account_id = 'fe030000-0000-4000-8000-000000000002') = 'cash',
  'the method it went by is on the row');
select t_assert((select settled_by from settlements
                  where account_id = 'fe030000-0000-4000-8000-000000000002') = 'fe030000-0000-4000-8000-000000000001',
  'the admin who recorded it is on the row');
select t_assert((select sum(amount) from ledger_entries
                  where account_id = 'fe030000-0000-4000-8000-000000000002' and entry_type = 'settlement') = 1500,
  'the ledger entry is the negation of the settlement: money out adds to the balance');
select t_assert((select count(*) from ledger_entries
                  where account_id = 'fe030000-0000-4000-8000-000000000002'
                    and entry_type = 'settlement' and settlement_id is not null) = 1,
  'the entry is tied to its settlement row');
select t_assert(money_balance('rider', 'fe030000-0000-4000-8000-000000000002') = -500,
  'half paid: he is still owed 500');
select t_assert(rider_cash_held('fe030000-0000-4000-8000-000000000002') = -500,
  'and the cash in hand is the same number, because a payout writes the entry it sums');

-- 4. the rest, by wallet; then a hand-in on a later order, so neither direction
--    locks the other out
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fe030000-0000-4000-8000-000000000001"}', false);
select t_assert(t_ms($q$select admin_payout('fe030000-0000-4000-8000-000000000002', 500, 'wallet')$q$) = 'ok',
  'the rest of what is owed can go by wallet');
select t_assert(t_ms($q$select admin_payout('fe030000-0000-4000-8000-000000000002', 1, 'cash')$q$)
  = 'admin_money:nothing_owed', 'once he is paid up there is nothing left to pay');
reset role;
select t_assert(money_balance('rider', 'fe030000-0000-4000-8000-000000000002') = 0,
  'the balance is zero after the second payout');
select t_assert((select method from settlements
                  where account_id = 'fe030000-0000-4000-8000-000000000002' and amount = -500) = 'wallet',
  'the wallet payout says so on its own row');
select t_assert(rider_cash_held('fe030000-0000-4000-8000-000000000002') = 0,
  'the cash in hand is zero too');

insert into ledger_entries (account_type, account_id, entry_type, amount, created_by) values
  ('rider', 'fe030000-0000-4000-8000-000000000002', 'cash_collected', 4000,
   'fe030000-0000-4000-8000-000000000001');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fe030000-0000-4000-8000-000000000001"}', false);
select t_assert(t_ms($q$select admin_payout('fe030000-0000-4000-8000-000000000002', 100, 'cash')$q$)
  = 'admin_money:nothing_owed', 'a rider who owes money again cannot be paid');
select t_assert(t_ms($q$select admin_settle('rider', 'fe030000-0000-4000-8000-000000000002', 4000)$q$) = 'ok',
  'and the hand-in direction still works on the same account');
reset role;
select t_assert((select method from settlements
                  where account_id = 'fe030000-0000-4000-8000-000000000002' and amount > 0) = 'cash',
  'a hand-in is recorded as cash, which is the only way money comes in');
select t_assert(money_balance('rider', 'fe030000-0000-4000-8000-000000000002') = 0,
  'and the account is square again');

-- 5. the rider's own statement keeps the two directions apart and positive
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fe030000-0000-4000-8000-000000000002"}', false);
select t_assert((rider_statement() ->> 'paid_out')::bigint = 2000, 'the statement says what he was paid');
select t_assert((rider_statement() ->> 'handed_in')::bigint = 4000, 'and what he handed in');
select t_assert((rider_statement() ->> 'balance')::bigint = 0, 'with a balance of zero');
reset role;

rollback;
