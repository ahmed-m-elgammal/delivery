-- 0260: a wallet payment may only be declared on an order that can take one,
-- and the money it promises is held against the cap.
--
-- QA, 21 Dec 2026, the worst of the money bugs: nothing ever made an order a
-- wallet order. place_order writes 'cash' (0035:213) and neither submit nor
-- declare touched it, so a customer could pay by wallet, be told they had paid,
-- and still be shown a rider collecting the full amount at the door. 0248-0250
-- were inert until that was fixed. The fix is a trigger on the claim rather than
-- a rewrite of the two callers: the claim is the moment a payment is promised,
-- and submit (0242), declare (0239) and anything added later all go through it.
--
-- The switch (0247) is not checked here: it gates what a customer is offered, and
-- an admin attaching real money (0239) has to be able to record it.

-- 1. an order that can take a wallet payment, and the one state change that
--    makes it a wallet order. One question, asked here and by the customer's
--    submit (0264): is this order's money already settled?
create or replace function wallet_order_settled(p_order_id uuid) returns boolean
language sql stable security definer set search_path = public, pg_temp as $$
  select exists (select 1 from ledger_entries le
                  where le.order_id = p_order_id and le.entry_type = 'cash_collected')
      or exists (select 1
                   from order_parts p
                   join status_steps ss on ss.flow_code = p.flow_code and ss.code = p.status_code
                  where p.order_id = p_order_id and ss.is_terminal and ss.kind = 'normal')
$$;

revoke execute on function wallet_order_settled(uuid) from public, anon;
grant execute on function wallet_order_settled(uuid) to authenticated, service_role;

create or replace function wallet_claim_requires_a_payable_order() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_order orders%rowtype;
begin
  -- confirming a claim that already exists is the money arriving, not a promise:
  -- the order was made a wallet order when the claim was declared, and the
  -- confirmation paths (0238, 0239) check the order on their own way in
  if tg_op = 'update' and new.status <> 'declared' then
    return new;
  end if;
  -- a claim inserted already confirmed is a person attaching a real transfer by
  -- hand (0239), which is the same promise and the same state change
  if new.status not in ('declared', 'confirmed') then
    return new;
  end if;

  select * into v_order from orders where id = new.order_id for update;
  if not found then
    raise exception 'order not found' using errcode = 'P0002';
  end if;

  if v_order.cancelled_at is not null then
    raise exception 'this order is cancelled' using errcode = '22023';
  end if;

  -- delivered, or its cash already in the ledger: the money for this order has
  -- already been settled one way, and a second payment is a refund, not a payment
  if wallet_order_settled(v_order.id) then
    raise exception 'this order has already been settled' using errcode = '22023';
  end if;

  -- an order that does not collect at the door is already paid some other way.
  -- The wallet is the exception and has to be: the first attempt on this order
  -- already made it a wallet order, and a second attempt, a wrong code typed
  -- first, or the admin's declare are the same payment tried again.
  if v_order.payment_method is distinct from 'wallet'
     and not method_collects_at_door(v_order.payment_method) then
    raise exception 'this order is already paid by %', v_order.payment_method
      using errcode = '22023';
  end if;

  -- the state change, atomically with the claim: the order becomes a wallet order
  -- the moment someone promises to pay it, so an abandoned checkout leaves a cash
  -- order behind and the rider is never told to collect money that has arrived.
  update orders set payment_method = 'wallet' where id = v_order.id;

  return new;
end $$;

create trigger wallet_payment_claims_payable_order
  before insert or update of status on wallet_payment_claims
  for each row execute function wallet_claim_requires_a_payable_order();

-- 2. a vendor refusal is the commonest way an order ends, and it never touches
--    orders.cancelled_at, so the claim stayed confirmed and the money stranded
create or replace function wallet_claim_follows_refusal() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if new.status_code <> 'rejected' then
    return new;
  end if;
  update wallet_payment_claims
     set status = 'cancelled'
   where order_id = new.order_id and status = 'declared';
  update wallet_payment_claims
     set refund_owed_at = now()
   where order_id = new.order_id and status = 'confirmed' and refund_owed_at is null;
  return new;
end $$;

create trigger order_events_release_wallet_claim
  after insert on order_events
  for each row execute function wallet_claim_follows_refusal();

-- 3. a refund that has been handed back is a different fact from one that is
--    owed, and until now nothing could say so
alter table wallet_payment_claims
  add column if not exists refunded_at timestamptz,
  add column if not exists refunded_by uuid references users (id),
  add column if not exists refund_note text;

comment on column wallet_payment_claims.refunded_at is
  'When the money was handed back, so the list can be cleared. refund_owed_at says the customer is owed it.';

create or replace function admin_wallet_refund_done(p_claim_id uuid, p_note text default null)
returns jsonb
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_claim wallet_payment_claims%rowtype;
begin
  if not is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;

  select * into v_claim from wallet_payment_claims where id = p_claim_id for update;
  if not found then
    raise exception 'claim not found' using errcode = 'P0002';
  end if;
  if v_claim.refund_owed_at is null then
    raise exception 'nothing is owed on this claim' using errcode = '22023';
  end if;
  if v_claim.refunded_at is not null then
    return jsonb_build_object('ok', true, 'already', true, 'refundedAt', v_claim.refunded_at);
  end if;

  update wallet_payment_claims
     set refunded_at = now(), refunded_by = (select auth.uid()),
         refund_note = nullif(btrim(coalesce(p_note, '')), '')
   where id = p_claim_id;

  return jsonb_build_object('ok', true, 'claimId', p_claim_id);
end $$;

revoke execute on function admin_wallet_refund_done(uuid, text) from public, anon;
grant execute on function admin_wallet_refund_done(uuid, text) to authenticated;

drop function if exists admin_wallet_refunds(int);

-- the list says which are still owed and which are done, and can be asked for
-- either
create or replace function admin_wallet_refunds(p_limit int default 100, p_open_only boolean default true)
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
             'refundedAt', c.refunded_at,
             'refundNote', c.refund_note,
             'messageId', c.inbound_message_id,
             'reference', m.parsed_reference,
             'payerWallet', m.parsed_payer_wallet) order by c.refund_owed_at desc)
      from wallet_payment_claims c
      join orders o on o.id = c.order_id
      left join inbound_wallet_messages m on m.id = c.inbound_message_id
     where c.refund_owed_at is not null
       and (not coalesce(p_open_only, true) or c.refunded_at is null)
     limit v_limit), '[]'::jsonb));
end $$;

revoke execute on function admin_wallet_refunds(int, boolean) from public, anon;
grant execute on function admin_wallet_refunds(int, boolean) to authenticated;

-- 4. the cap has to hold the money that is on its way, not only the money that
--    has landed: two customers at the same moment both saw room, and the second
--    could push the wallet past its daily cap while the first transfer was still
--    in the air.
--
-- A claim does not name the wallet it will pay into, so the promise is held
-- against EVERY wallet. That is the strict direction: it can only make the
-- switch happen earlier, and an earlier switch costs a customer a payment option
-- while a later one costs money that cannot arrive.
create or replace function wallet_pending_piasters() returns bigint
language sql stable security definer set search_path = public, pg_temp as $$
  select coalesce(sum(c.amount_piasters), 0)::bigint
    from wallet_payment_claims c
    join orders o on o.id = c.order_id
   where c.status = 'declared'
     and c.expires_at is not null and c.expires_at > now()
     and o.cancelled_at is null
$$;

comment on function wallet_pending_piasters() is
  'Money promised to a wallet and not yet arrived: live claims. Held against every wallet because a claim does not name one, which is the strict direction.';

revoke execute on function wallet_pending_piasters() from public, anon;
grant execute on function wallet_pending_piasters() to authenticated, service_role;

-- wallet_cap_status, from 0246, with that promise added to what a wallet is
-- treated as already holding. The checkout's own read is 0266, because it also
-- has to tell the customer the truth about the switch.
create or replace function wallet_cap_status(p_wallet text default null, p_amount bigint default null)
returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_wallet text := coalesce(nullif(btrim(p_wallet), ''),
                            nullif(btrim(coalesce(setting_text('wallet_payment_number'), '')), ''));
  v_day_cap bigint := coalesce(setting_num('wallet_daily_cap')::bigint, 6000000);
  v_month_cap bigint := coalesce(setting_num('wallet_monthly_cap')::bigint, 20000000);
  v_day_start timestamptz := date_trunc('day', now() at time zone 'Africa/Cairo') at time zone 'Africa/Cairo';
  v_month_start timestamptz := date_trunc('month', now() at time zone 'Africa/Cairo') at time zone 'Africa/Cairo';
  v_day bigint;
  v_month bigint;
  v_want bigint := coalesce(p_amount, 0);
begin
  -- the cap is Ali's numbers: what the wallet has taken today and this month, and
  -- what is left. A customer needs none of that - the checkout answers them with
  -- a number to pay and whether to offer it (0266) - so this one is admin only.
  if not is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;

  select coalesce(sum(m.parsed_amount_piasters)
                    filter (where coalesce(m.message_at, m.received_at, m.created_at) >= v_day_start), 0),
         coalesce(sum(m.parsed_amount_piasters), 0)
    into v_day, v_month
    from inbound_wallet_messages m
   -- a message we could not attribute might have landed in this wallet, so it
   -- counts against this wallet too. Counting it against the main number only
   -- would let the overflow be offered past its cap, which is the direction
   -- where a customer sends money that cannot arrive.
   where (m.wallet = v_wallet or m.wallet is null)
     and m.kind = 'incoming'
     and m.parsed_amount_piasters is not null
     and coalesce(m.message_at, m.received_at, m.created_at) >= v_month_start;

  -- money promised and not yet arrived is money the wallet cannot promise twice
  v_day := v_day + wallet_pending_piasters();
  v_month := v_month + wallet_pending_piasters();

  return jsonb_build_object(
    'wallet', v_wallet,
    'dayReceivedPiasters', v_day,
    'dayCapPiasters', v_day_cap,
    'dayRemainingPiasters', greatest(v_day_cap - v_day, 0),
    'monthReceivedPiasters', v_month,
    'monthCapPiasters', v_month_cap,
    'monthRemainingPiasters', greatest(v_month_cap - v_month, 0),
    -- the next Cairo midnight, not this instant plus a day: the two nights the
    -- clocks change are not twenty-four hours long
    'resetsAt', date_trunc('day', (now() at time zone 'Africa/Cairo') + interval '1 day') at time zone 'Africa/Cairo',
    -- a null amount asks "is there room for anything", which is a question about
    -- acceptsMore, not about accepting zero
    'acceptsAmount', case when p_amount is null then v_day < v_day_cap and v_month < v_month_cap
                          else (v_day + v_want <= v_day_cap) and (v_month + v_want <= v_month_cap) end,
    'acceptsMore', v_day < v_day_cap and v_month < v_month_cap);
end $$;


revoke execute on function wallet_cap_status(text, bigint) from public, anon;
grant execute on function wallet_cap_status(text, bigint) to authenticated;
