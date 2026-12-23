-- 0283: the USSD string is only for a customer the wallet is open to. Rolls back.
--
-- wallet_ussd_string is granted to every signed-in user and reads nothing but
-- the two settings, so any customer could call it and be handed the wallet
-- number while wallet_customer_payments_enabled was off. Every other way in
-- checks that switch; this one was the way round them.
reset role;
begin;
select set_config('request.jwt.claims', '', true);

insert into auth.users (id) values ('fc283000-0000-4000-8000-000000000001');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('fc283000-0000-4000-8000-000000000001', 'google', true, 'T283 Customer', '01000028301');

create or replace function t_fails_283(p_sql text, p_state text) returns boolean
language plpgsql as $f$
begin
  execute p_sql;
  return false;
exception when others then
  return sqlstate = p_state;
end $f$;
grant execute on function t_fails_283(text, text) to authenticated;

-- the two settings the string is built from, whatever an earlier file left
update settings set value = to_jsonb('01025846123'::text) where key = 'wallet_payment_number';
update settings set value = to_jsonb('*9*7*{price}*{number}#'::text) where key = 'wallet_payment_ussd_template';

-- off, which is how the project ships it
update settings set value = 'false'::jsonb where key = 'wallet_customer_payments_enabled';
select t_as_authenticated('fc283000-0000-4000-8000-000000000001');
select t_assert(
  t_fails_283($q$select wallet_ussd_string(500)$q$, '22023'),
  'with the switch off a signed-in customer cannot read the wallet number out of the string');

-- and on, the string is the one the checkout shows
reset role;
select set_config('request.jwt.claims', '', true);
update settings set value = 'true'::jsonb where key = 'wallet_customer_payments_enabled';
select t_as_authenticated('fc283000-0000-4000-8000-000000000001');
select t_assert(
  (select wallet_ussd_string(500)) = '*9*7*5*01025846123#',
  'with the switch on it is the template with the price and the number filled in');
select t_assert(
  (select wallet_ussd_string(507)) = '*9*7*5.07*01025846123#',
  'and the price reads as the customer sees it: 507 piasters is 5.07');

reset role;
select set_config('request.jwt.claims', '', true);
update settings set value = 'false'::jsonb where key = 'wallet_customer_payments_enabled';
rollback;
