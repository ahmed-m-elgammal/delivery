-- 0321: the vendor's payouts screen names refused food apart, and always carries
-- the last payout that went out.
--
-- Ali, 22 Dec 2026: the vendor "gets his money at the end of the day and he
-- already know that by its dashboard right then he know that i own him 100 and
-- he will get it in at the end of the day".
--
-- The screen already reads the same ledger the admin settles against (0059), so
-- the two cannot disagree about the balance. Two things it could not say:
--
--   1. How much of the money is refused orders Marketak paid for anyway. 0024
--      credits a refused part's food as its own entry, and the screen folded it
--      into the food total, so a shopkeeper saw a refused order looking like an
--      ordinary one he was paid for.
--   2. Whether any payout exists at all when the newest page of the ledger is
--      full of orders. The screen drew its payout history from that page, so a
--      vendor whose last payout sat below the page line read "No payout has
--      gone out yet", which is a wrong statement about his money.
--
-- Both answers come from the same ledger_entries rows, so nothing new is stored
-- and the admin's own read (admin_ledger_statement, admin_settlement_accounts)
-- keeps the same balance. The shape is additive: food, adjustments, settled,
-- balance and rows keep their meaning.

create or replace function vendor_payouts(p_vendor uuid, p_limit int default 20, p_before bigint default null)
returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if auth.uid() is null then perform money_fail('not_signed_in'); end if;
  if not (is_admin() or is_vendor_member(p_vendor)) then perform money_fail('not_your_vendor'); end if;
  return jsonb_build_object(
    'food', (select coalesce(sum(amount), 0) from ledger_entries
              where account_type = 'vendor' and account_id = p_vendor and entry_type = 'vendor_food_due'),
    -- the refused food of 0024, counted on its own line
    'refusals', (select coalesce(sum(amount), 0) from ledger_entries
                  where account_type = 'vendor' and account_id = p_vendor and entry_type = 'refusal_food_due'),
    'adjustments', (select coalesce(sum(amount), 0) from ledger_entries
                     where account_type = 'vendor' and account_id = p_vendor and entry_type = 'adjustment'),
    'settled', (select coalesce(-sum(amount), 0) from ledger_entries
                 where account_type = 'vendor' and account_id = p_vendor and entry_type = 'settlement'),
    'balance', money_balance('vendor', p_vendor),
    -- the last money that went out, whichever page of the ledger it sits on;
    -- null when nothing has been paid yet, which is the only time the screen
    -- may say so
    'last_settlement', (
      select jsonb_build_object('at', e.created_at, 'amount', -e.amount)
        from ledger_entries e
       where e.account_type = 'vendor' and e.account_id = p_vendor
         and e.entry_type = 'settlement'
       order by e.id desc
       limit 1),
    'rows', money_statement('vendor', p_vendor, p_limit, p_before));
end $$;
