-- 0305: the two refusals the app knows by name.
--
-- The screen turns a refusal into a line from a code
-- (packages/balance: withdrawalFailureFor). 0298 raised prose, so every
-- refusal fell through to "could not send the request" and the customer
-- retyped the same wrong number. What is asserted here is the code, not the
-- wording: the words live in the app, in both languages.
-- Rolls back.
reset role;
begin;
select set_config('request.jwt.claims', '', true);

insert into auth.users (id) values
  ('fc293000-0000-4000-8000-000000000001');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fc293000-0000-4000-8000-000000000001', 'google', true, 'T293 Customer', '01000029302');

-- a thousand piasters of refund money, as 0282 would have credited it
select customer_balance_credit('fc293000-0000-4000-8000-000000000001', 1000,
                               'refund_message', 'message',
                               'fc293900-0000-4000-8000-000000000001');

-- The refusal, as the app sees it: the state, and whether the message carries
-- the code it keys on.
create or replace function t_refuses_293(p_sql text, p_state text, p_code text)
returns boolean
language plpgsql as $f$
begin
  execute p_sql;
  return false;
exception when others then
  return sqlstate = p_state and position(p_code in sqlerrm) > 0;
end $f$;
grant execute on function t_refuses_293(text, text, text) to authenticated;

select t_as_authenticated('fc293000-0000-4000-8000-000000000001');

-- 1. a number that is not a wallet number
select t_assert(
  t_refuses_293($q$select request_balance_withdrawal(100, '0101234')$q$,
                '22023', 'withdrawal:not_a_wallet'),
  'a ten-digit number is refused with the code the screen reads as "not a wallet number"');
select t_assert(
  t_refuses_293($q$select request_balance_withdrawal(100, '01312345678')$q$,
                '22023', 'withdrawal:not_a_wallet'),
  'and a prefix the wallet network does not carry is refused the same way');
select t_assert(
  t_refuses_293($q$select request_balance_withdrawal(100, '0101234567a')$q$,
                '22023', 'withdrawal:not_a_wallet'),
  'a letter in the number is not a wallet number either');

-- 2. more than the balance
select t_assert(
  t_refuses_293($q$select request_balance_withdrawal(1001, '01012345678')$q$,
                '22023', 'withdrawal:over_the_balance'),
  'asking for one piaster more than the balance says the balance does not cover it');

-- 3. neither refusal moved the money or wrote a request
select t_assert(
  (select count(*) from customer_balance_withdrawals
    where user_id = 'fc293000-0000-4000-8000-000000000001') = 0,
  'no refusal wrote a request');
select t_assert(
  (customer_balance_statement() ->> 'balancePiasters')::bigint = 1000,
  'and no refusal touched the balance');

-- 4. the request that is allowed still lands, and its number is the wallet's
select t_assert(
  (request_balance_withdrawal(1000, '010 1234 5678') ->> 'ok')::boolean,
  'a wallet number with the spaces a person types is a request');
select t_assert(
  (select destination from customer_balance_withdrawals
    where user_id = 'fc293000-0000-4000-8000-000000000001') = '01012345678',
  'stored as eleven digits, so Ali sends to a number, not to a shape');
select t_assert(
  (customer_balance_statement() ->> 'balancePiasters')::bigint = 0,
  'and the money left the balance when he asked');

rollback;
