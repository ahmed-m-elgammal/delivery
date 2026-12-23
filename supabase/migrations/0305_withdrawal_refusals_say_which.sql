-- 0305: a refusal the customer can act on.
--
-- 0298 refuses a wrong number and an amount above the balance with a sentence
-- and errcode 22023. The app's withdrawalFailureFor (packages/balance) keys on
-- a code - 'withdrawal:not_a_wallet', 'withdrawal:over_the_balance' - and the
-- database raised prose, so every refusal fell through to the generic failure:
-- the customer was told "could not send the request" for a number with ten
-- digits, and retyped the same ten digits.
--
-- The words stay in the app, in both languages (AGENTS.md rule 2). The
-- database answers the code the app knows, and only the code.
--
-- Nothing else about 0298 changes: the money still leaves the balance in the
-- same transaction that records the request, the same guards, the same grants.
create or replace function request_balance_withdrawal(p_amount bigint, p_number text)
returns jsonb
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := (select auth.uid());
  v_number text := wallet_digits(p_number);
  v_balance bigint;
  v_id uuid;
  v_entry uuid;
begin
  if v_uid is null then
    raise exception 'sign in to ask for your money' using errcode = '42501';
  end if;
  if coalesce(p_amount, 0) <= 0 then
    raise exception 'a withdrawal has to be more than zero' using errcode = '22023';
  end if;
  -- an Egyptian mobile number: 11 digits, 010/011/012/015. The money goes to a
  -- wallet, so a landline or a half-typed number is refused here rather than
  -- discovered by Ali at the transfer screen. The code, not the sentence: the
  -- screen says "that is not a wallet number" in the customer's own language.
  if v_number is null or v_number !~ '^01[0125][0-9]{8}$' then
    raise exception 'withdrawal:not_a_wallet' using errcode = '22023';
  end if;

  v_balance := customer_balance_piasters(v_uid);
  if v_balance < p_amount then
    raise exception 'withdrawal:over_the_balance' using errcode = '22023';
  end if;

  insert into customer_balance_withdrawals
    (user_id, amount_piasters, destination, status)
  values (v_uid, p_amount, v_number, 'requested')
  returning id into v_id;

  -- the money leaves the balance now: a request he could still spend would be
  -- a request Ali pays twice
  insert into customer_balance_entries
    (user_id, amount_piasters, reason, source_kind, source_id, note)
  values (v_uid, -p_amount, 'withdrawal_requested', 'withdrawal', v_id, v_number)
  returning id into v_entry;

  update customer_balance_withdrawals set debit_entry_id = v_entry where id = v_id;

  return jsonb_build_object(
    'ok', true,
    'withdrawalId', v_id,
    'amountPiasters', p_amount,
    'destination', v_number,
    'requestedAt', now(),
    'balancePiasters', customer_balance_piasters(v_uid));
end $$;

revoke execute on function request_balance_withdrawal(bigint, text) from public, anon;
grant execute on function request_balance_withdrawal(bigint, text) to authenticated;
