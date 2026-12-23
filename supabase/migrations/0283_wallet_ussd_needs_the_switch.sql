-- 0283: the USSD string is only for a customer the wallet is open to.
--
-- Audit, 22 Dec 2026. wallet_ussd_string(bigint) was granted to every signed-in
-- user and read nothing but the two settings, so any customer could call it and
-- be handed the wallet number and the whole string to dial while
-- wallet_customer_payments_enabled was off. Every other way in checks that
-- switch - submit_wallet_payment and declare_wallet_payment refuse with it off
-- (0264), the confirmation SMS is not queued (0247), the checkout withholds the
-- number (0266) - and this one function was the way round all of them.
--
-- The check is the same sentence they use, so one screen reading the error has
-- one thing to say. The body is 0242's, unchanged: the template and the number
-- from the settings, the price as the customer sees it.
--
-- Nothing is granted differently: the function keeps the EXECUTE it had, and the
-- callers that legitimately need it (submit_wallet_payment, after its own switch
-- check) still reach it.

create or replace function wallet_ussd_string(p_price_piasters bigint)
returns text
language plpgsql stable security definer set search_path = public, pg_temp as $$
begin
  -- the number and the string are what a customer pays into: with the switch off
  -- there is no such customer, and a signed-in caller asking directly is not one
  if not coalesce(setting_bool('wallet_customer_payments_enabled'), false) then
    raise exception 'wallet payments are switched off' using errcode = '22023';
  end if;

  return replace(
           replace(coalesce(setting_text('wallet_payment_ussd_template'), '*9*7*{price}*{number}#'),
                   '{price}', trim(trailing '.' from trim(trailing '0' from to_char(p_price_piasters / 100.0, 'FM999999990.00')))),
           '{number}', coalesce(setting_text('wallet_payment_number'), ''));
end $$;

revoke execute on function wallet_ussd_string(bigint) from public, anon;
grant execute on function wallet_ussd_string(bigint) to authenticated;
