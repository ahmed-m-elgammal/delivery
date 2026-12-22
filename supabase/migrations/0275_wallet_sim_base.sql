-- 0275: the SIM's own numbering, read the way the phone writes it.
--
-- The gateway numbers SIMs 1 to 3 in its published send API ("simNumber: SIM
-- card slot number (1-3)"), the phone sends slotIndex + 1, and the webhook
-- stores that same number in inbound_wallet_messages.sim_number. So 1 is the
-- main wallet and 2 is the second one.
--
-- 0238 read it zero-based: `p_sim = 1` meant the overflow, and 0246's column
-- comment said "slot 0 is the main wallet, slot 1 the overflow". On the primary
-- path that made no difference, because the message names the receiving wallet
-- in full and that wins. On the fallback path the slot is the only thing that
-- says which wallet took the money, so the two wallets were swapped: a payment
-- that arrived on the main SIM was counted against the overflow and the other
-- way round. That is the cap measured on the wrong number, and the cap is what
-- decides which wallet the checkout offers - so the customer can be shown a
-- wallet that cannot take their money.
--
-- The phone is right and the server is wrong: this changes the reading, not the
-- phone. Nothing is backfilled as a value, because the column has always held
-- the payload's own number and the rows already say 1 for the main SIM; what is
-- recomputed below is the wallet those rows were attributed to.
--
-- The other readers of the column interpret nothing: admin_wallet_inbound
-- (0246, 0252) and the refund list (0262) all emit 'simNumber', r.sim_number to
-- the screen, and the screen shows the number the phone sent.

create or replace function wallet_of_message(p_payee text, p_recipient text, p_sim smallint)
returns text language sql stable security definer set search_path = public, pg_temp as $$
  select coalesce(
    nullif(btrim(p_payee), ''),
    nullif(btrim(p_recipient), ''),
    case when p_sim = 2
         then nullif(btrim(coalesce(setting_text('wallet_overflow_number'), '')), '') end,
    nullif(btrim(coalesce(setting_text('wallet_payment_number'), '')), ''))
$$;

comment on column inbound_wallet_messages.sim_number is
  'SIM the SMS arrived on, from the webhook payload simNumber: 1 is the main wallet, 2 the overflow, in the gateway''s own 1-3 numbering. Null on rows written before this column, and whenever the phone does not report it. A 0 is treated as unattributed and falls back to the main number.';

-- The rows already stored were attributed with the old reading. Recompute the
-- wallet from the same fields the trigger uses: a row whose payee or recipient
-- names the wallet does not move, and only the ones that fell through to the
-- slot do. A 0 is now "the phone did not say", which is what it means - it can
-- only have come from tools/wallet_flow_e2e.mjs, fixed in the same change.
update inbound_wallet_messages
   set wallet = wallet_of_message(payee_wallet, recipient_wallet, sim_number)
 where wallet is distinct from wallet_of_message(payee_wallet, recipient_wallet, sim_number);
