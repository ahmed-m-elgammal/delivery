-- 0300: a withdrawal that could not be sent says so.
--
-- 0284 puts the money back in the balance when an admin cancels a request, and
-- nothing told the customer. He asked for cash, was promised 24 to 48 hours,
-- and the next thing he knows the money is in a balance he did not ask for. The
-- app cannot say it either: the only truth about a withdrawal is its row, so
-- the notice has to be written where the row changes, not inferred on a screen.
--
-- Same shape as the credit notice in 0282: a notifications row with a type, a
-- text key and the numbers, and 0047's trigger pushes it. No sentence is stored
-- or sent (AGENTS.md rule 2); the app owns the words in both languages.

create or replace function customer_balance_withdrawal_cancelled_notice() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if new.status <> 'cancelled' or old.status = 'cancelled' then
    return new;
  end if;

  insert into notifications (user_id, type, text_key, params)
  values (new.user_id, 'wallet_refund_returned', 'wallet.refund_returned',
          jsonb_build_object('amountPiasters', new.amount_piasters,
                             'balancePiasters', customer_balance_piasters(new.user_id),
                             'reason', new.cancel_reason));
  return new;
end $$;

comment on function customer_balance_withdrawal_cancelled_notice() is
  'A withdrawal the admin could not send puts the money back in the balance (0284) and tells the customer here.';

revoke execute on function customer_balance_withdrawal_cancelled_notice() from public, anon, authenticated;

drop trigger if exists customer_balance_withdrawals_tell_the_customer on customer_balance_withdrawals;
create trigger customer_balance_withdrawals_tell_the_customer
  after update of status on customer_balance_withdrawals
  for each row execute function customer_balance_withdrawal_cancelled_notice();
