-- The deletion guard asks "does this rider hold cash?", and the sum that answers
-- it is the one over the three entry types that move cash in his hand:
-- cash_collected, rider_earning, settlement. Not the balance, which also carries
-- every other entry type on the account.
--
-- Three riders, each one a different way the balance and the cash disagree:
--   A. collected 10000, earned 10000, and a 2000 adjustment debt. Cash in hand 0.
--      The balance reads -2000, so a guard on the balance refuses a rider holding
--      nothing. Must be ALLOWED.
--   B. collected 10000, and a 10000 credit of another type (platform_fee) on his
--      account. Cash in hand 10000. The two cancel, so the balance reads 0 and a
--      guard on the balance waves through a rider carrying the company's money.
--      Must be REFUSED (rider:cash_unsettled).
--   C. 090's settled rider: collected 18500, earned 2500, handed in 16000. Cash in
--      hand 0, balance 0. He keeps his earnings out of the cash and hands in the
--      rest, which is how the repo settles (053, 090, 091). Must stay ALLOWED.
--
-- A and B are the cases that fail on the old guard; C is here so the fix cannot
-- buy A and B by breaking the flow that already works.
-- Runs as the authenticated role. Rolls back. Ids use the fb93 prefix.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) values
  ('fb930000-0000-4000-8000-000000000001'), ('fb930000-0000-4000-8000-000000000002'),
  ('fb930000-0000-4000-8000-000000000003'), ('fb930000-0000-4000-8000-000000000004');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fb930000-0000-4000-8000-000000000001', 'google', true, 'Customer', '01000000021'),
  ('fb930000-0000-4000-8000-000000000002', 'google', true, 'Debt No Cash', '01000000022'),
  ('fb930000-0000-4000-8000-000000000003', 'google', true, 'Cash Behind Credit', '01000000023'),
  ('fb930000-0000-4000-8000-000000000004', 'google', true, 'Settled Up', '01000000024');
insert into user_roles (user_id, role, status) values
  ('fb930000-0000-4000-8000-000000000002', 'rider', 'approved'),
  ('fb930000-0000-4000-8000-000000000003', 'rider', 'approved'),
  ('fb930000-0000-4000-8000-000000000004', 'rider', 'approved');
insert into riders (user_id, is_online) values
  ('fb930000-0000-4000-8000-000000000002', true),
  ('fb930000-0000-4000-8000-000000000003', true),
  ('fb930000-0000-4000-8000-000000000004', true);
insert into orders (id, customer_id, address_line, address_phone, items_total,
                    delivery_fee_total, delivery_discount, total_payable) values
  ('fb933000-0000-4000-8000-000000000001', 'fb930000-0000-4000-8000-000000000001',
   '12 Nile St', '01099999999', 15000, 3125, 0, 18125);

-- A: cash fully explained by his own earning, plus a debt of another type
insert into ledger_entries (account_type, account_id, order_id, entry_type, amount) values
  ('rider', 'fb930000-0000-4000-8000-000000000002', 'fb933000-0000-4000-8000-000000000001', 'cash_collected', 10000),
  ('rider', 'fb930000-0000-4000-8000-000000000002', 'fb933000-0000-4000-8000-000000000001', 'rider_earning', -10000),
  ('rider', 'fb930000-0000-4000-8000-000000000002', null, 'adjustment', -2000);
-- B: cash in hand, cancelled in the total by a credit of another type. The sign
-- is the ledger's: a negative row credits the account, and that is what hides
-- the cash from a sum over every entry type.
insert into ledger_entries (account_type, account_id, order_id, entry_type, amount) values
  ('rider', 'fb930000-0000-4000-8000-000000000003', 'fb933000-0000-4000-8000-000000000001', 'cash_collected', 10000),
  ('rider', 'fb930000-0000-4000-8000-000000000003', null, 'platform_fee', -10000);
-- C: settled up, earnings kept out of the cash, nothing left in hand
insert into ledger_entries (account_type, account_id, order_id, entry_type, amount) values
  ('rider', 'fb930000-0000-4000-8000-000000000004', 'fb933000-0000-4000-8000-000000000001', 'cash_collected', 18500),
  ('rider', 'fb930000-0000-4000-8000-000000000004', 'fb933000-0000-4000-8000-000000000001', 'rider_earning', -2500),
  ('rider', 'fb930000-0000-4000-8000-000000000004', null, 'settlement', -16000);

create or replace function t_act_zz(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $f$;
grant execute on function t_act_zz(text) to authenticated;

-- the fixtures read the way the guard should, not the way the balance does
select t_assert((select sum(amount) from ledger_entries
                  where account_type = 'rider' and account_id = 'fb930000-0000-4000-8000-000000000002') = -2000,
  'fixture A: the balance is negative although he holds no cash');
select t_assert((select sum(amount) from ledger_entries
                  where account_type = 'rider' and account_id = 'fb930000-0000-4000-8000-000000000003') = 0,
  'fixture B: the balance is zero although he is carrying 10000 of cash');
select t_assert((select sum(amount) from ledger_entries
                  where account_type = 'rider' and account_id = 'fb930000-0000-4000-8000-000000000004') = 0,
  'fixture C: settled rider, balance zero');

-- A: a debt of another type is not cash in his hand
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fb930000-0000-4000-8000-000000000002"}', false);
select t_assert(t_act_zz($q$select request_my_account_deletion()$q$) = 'ok',
  'case A: allowed, a negative balance from a debt is not cash he is carrying');
reset role;
select t_assert((select deletion_requested_at is not null from users where id = 'fb930000-0000-4000-8000-000000000002'),
  'case A: the request is recorded');

-- B: cash in hand, whatever else the account carries
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fb930000-0000-4000-8000-000000000003"}', false);
select t_assert(t_act_zz($q$select request_my_account_deletion()$q$) = 'rider:cash_unsettled',
  'case B: refused, 10000 collected and not handed in, though the credit makes the total look settled');
reset role;
select t_assert((select deletion_requested_at is null from users where id = 'fb930000-0000-4000-8000-000000000003'),
  'case B: the refusal left the account untouched');

-- C: the flow that already works keeps working
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fb930000-0000-4000-8000-000000000004"}', false);
select t_assert(t_act_zz($q$select request_my_account_deletion()$q$) = 'ok',
  'case C: a rider who handed in his cash and kept his earning is allowed');
reset role;
select t_assert((select deletion_requested_at is not null from users where id = 'fb930000-0000-4000-8000-000000000004'),
  'case C: the request is recorded');
rollback;
