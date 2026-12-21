-- 0247: the exits from a waiting order, the deadline, the refund, and the flag.
--
-- QA, 21 Dec 2026. Four things this file settles, in the order they hurt.
--
-- 1. A customer could not cancel, and a vendor could not reject, while a payment
--    was waiting. order_parts_hold_while_paying (0242) raised on any status
--    change while a claim was declared, and both ways out write a status change
--    (0016's apply_order_event). So for up to wallet_payment_wait_min both exits
--    were blocked, and the customer saw a raw 23514 the app has no words for.
--    The hold was meant to stop the order moving FORWARD. It now lets a change
--    to a terminal status through, which is what cancel and reject are.
--
-- 2. A payment on a cancelled order disappeared. Nothing released a claim when
--    an order was cancelled, so a confirmed claim stayed confirmed, its message
--    stayed matched, and a matched message never reaches the queue. The money
--    was in the wallet, the order was dead, and no screen said a refund was
--    owed. A cancelled order now cancels its declared claim and marks its
--    confirmed one as a refund owed, and the ledger shows it.
--
-- 3. The deadline was only enforced by the cron sweep, which raises a notice and
--    does nothing when pg_cron is absent. match_wallet_message now expires a
--    claim whose wait has run out at the moment it decides, so the deadline
--    holds even with no scheduler (0238).
--
-- 4. Nothing the customer sees is on until Ali switches it on: one boolean in
--    the settings the caps already use, off by default. It gates the customer's
--    confirmation SMS here, and wallet_checkout_status reports it so the
--    checkout call can consult the same flag (0246). The admin ledger is not
--    gated, deliberately: he needs to see rows arriving before customers do.

-- 1. the hold stops the order moving forward, not the ways out
create or replace function order_parts_hold_while_paying() returns trigger
language plpgsql as $$
begin
  if new.status_code is distinct from old.status_code
     and exists (select 1 from wallet_payment_claims c
                  where c.order_id = new.order_id and c.status = 'declared')
     -- a terminal step is an exit, not progress: cancelled and rejected have to
     -- work while the money is still unproven, or a customer is trapped in an
     -- order for as long as the wait lasts and a vendor cannot refuse it
     and not exists (select 1 from status_steps ss
                      where ss.flow_code = new.flow_code
                        and ss.code = new.status_code
                        and ss.is_terminal) then
    raise exception 'order % is waiting for its Vodafone Cash payment', new.order_id
      using errcode = '23514';
  end if;
  return new;
end $$;

-- 2. a cancelled order releases its claim, and a proven payment becomes a refund
alter table wallet_payment_claims
  add column if not exists refund_owed_at timestamptz;

comment on column wallet_payment_claims.refund_owed_at is
  'Set when the order was cancelled after its payment was confirmed: the money is in the wallet and someone owes it back. The claim stays confirmed - it is proof the transfer happened - and the ledger shows the row as a refund.';

create or replace function wallet_claim_follows_cancel() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if new.cancelled_at is not null and old.cancelled_at is null then
    update wallet_payment_claims
       set status = 'cancelled'
     where order_id = new.id and status = 'declared';
    update wallet_payment_claims
       set refund_owed_at = now()
     where order_id = new.id and status = 'confirmed' and refund_owed_at is null;
  end if;
  return new;
end $$;

create trigger orders_release_wallet_claim
  after update of cancelled_at on orders
  for each row execute function wallet_claim_follows_cancel();

-- 3. the flag. Off until Ali says otherwise, because everything the customer
-- sees sits behind it: the payment option at checkout and the confirmation SMS.
insert into settings (key, value, description) values
  ('wallet_customer_payments_enabled', 'false',
   'Show Vodafone Cash to customers and text them when their money arrives')
on conflict (key) do nothing;

insert into setting_rules (key, kind, min_value, max_value, options, nullable) values
  ('wallet_customer_payments_enabled', 'bool', null, null, null, false)
on conflict (key) do nothing;

create or replace function queue_wallet_payment_sms() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_order orders%rowtype;
begin
  if new.status <> 'confirmed' or (old.status = 'confirmed') then
    return new;
  end if;
  -- the flag. A payment confirmed while it is off is still recorded - the claim,
  -- the message and the order all keep it - but the customer is not texted.
  if not coalesce(setting_bool('wallet_customer_payments_enabled'), false) then
    return new;
  end if;

  select * into v_order from orders where id = new.order_id;
  insert into wallet_payment_sms (claim_id, order_id, phone, order_code, amount_piasters)
  values (new.id, new.order_id,
          coalesce(nullif(btrim(v_order.address_phone), ''),
                   (select nullif(btrim(u.phone), '') from users u where u.id = v_order.customer_id)),
          order_code(new.order_id), new.amount_piasters)
  on conflict (claim_id) do nothing;
  return new;
end $$;

-- 4. the refund list, so a cancelled order's money has a screen of its own
create or replace function admin_wallet_refunds(p_limit int default 100)
returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_limit int := least(greatest(coalesce(p_limit, 100), 1), 300);
begin
  if not is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;

  return jsonb_build_object('rows', coalesce((
    select jsonb_agg(jsonb_build_object(
             'claimId', c.id,
             'orderId', c.order_id,
             'orderCode', order_code(c.order_id),
             'amountPiasters', c.amount_piasters,
             'confirmedAt', c.confirmed_at,
             'cancelledAt', o.cancelled_at,
             'refundOwedAt', c.refund_owed_at,
             'messageId', c.inbound_message_id,
             'reference', m.parsed_reference,
             'payerWallet', m.parsed_payer_wallet) order by c.refund_owed_at desc)
      from wallet_payment_claims c
      join orders o on o.id = c.order_id
      left join inbound_wallet_messages m on m.id = c.inbound_message_id
     where c.refund_owed_at is not null
     limit v_limit), '[]'::jsonb));
end $$;

revoke execute on function admin_wallet_refunds(int) from public, anon;
grant execute on function admin_wallet_refunds(int) to authenticated;
