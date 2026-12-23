-- 0242: the customer's side of a Vodafone Cash payment, as Ali described it on
-- 21 Dec 2026, in his order: pick the method, read the USSD string, pay, type
-- the transaction code from the message, and the order is paid.
--
-- What the screen does and what this file has to make true:
--
--   The order waits. A wallet order is not confirmed when it is placed: it sits
--   in a waiting-for-payment state until the money is proven. There is no new
--   order status for that on purpose - the order status is a part's status, and
--   changing the flow would rewrite place_order and every screen that reads a
--   step. The wait is the claim below (status 'declared' until it is proven,
--   with an expiry - the same 'declared' 0238 already uses for a claim that is
--   not money yet), and
--   the part cannot move off 'placed' while a claim is awaiting: the vendor
--   cannot accept, cook or dispatch an order nobody has paid for.
--
--   The price is locked. While a claim is declared, orders.total_payable cannot
--   change, so an admin discount or a repair cannot move the number the
--   customer is paying under them mid-payment.
--
--   The code is the key, and it is used once. The transaction code the customer
--   types is رقم العملية, which Ali's two samples show is identical on the
--   sender's copy and ours (027097061332 both sides, same amount, same minute).
--   It is matched against a message we already hold, the amount has to equal
--   the order total exactly - the 1 EGP service fee is charged to the sender,
--   so no fee arithmetic belongs anywhere near this - and a message that has
--   already paid an order can never pay a second one (0237's trigger and the
--   unique index on wallet_payment_claims.inbound_message_id).
--
--   Re-checking is free. submit_wallet_payment is the one call the screen makes:
--   on entry, and then on its own every few seconds for a couple of minutes,
--   because the SMS lags the transfer. It is idempotent: the same call again
--   answers the same thing, and it never extends the deadline it set the first
--   time.
--
-- What is not built here. The customer app screen itself is Flutter, in
-- packages/cart and app/, and it is not in this change: it needs the ARB files
-- and the generated localizations, a ViewModel, widget tests in both languages
-- and a rendered screenshot, and none of that can be produced or verified
-- without the Flutter toolchain this work was done in. What the screen needs is
-- the three settings and the one function below, and docs/wallet-payments.md
-- spells out the states it has to draw.
--
-- The timeout is Ali's to set: how long an unpaid order waits is a business
-- number, so it is a setting with a default and no opinion attached. The sweep
-- that acts on it is 0243.

insert into settings (key, value, description) values
  ('wallet_payment_wait_min', '15', 'Minutes a Vodafone Cash order waits for its payment before it cancels'),
  ('wallet_payment_number', to_jsonb('01025846123'::text), 'The wallet number the customer pays, shown at checkout'),
  ('wallet_payment_ussd_template', to_jsonb('*9*7*{price}*{number}#'::text),
   'The USSD string at checkout; {price} is the order total in EGP and {number} the wallet number')
on conflict (key) do nothing;

insert into setting_rules (key, kind, min_value, max_value, options, nullable) values
  ('wallet_payment_wait_min', 'int', 1, 240, null, false),
  ('wallet_payment_number', 'phone', null, null, null, false)
on conflict (key) do nothing;

-- a claim now has a deadline behind it: 'declared' means declared and not yet
-- proven, which is exactly the waiting state, so no new status is needed
alter table wallet_payment_claims drop constraint wallet_payment_claims_status_check;
alter table wallet_payment_claims
  add constraint wallet_payment_claims_status_check
  check (status in ('declared', 'confirmed', 'expired', 'cancelled'));
alter table wallet_payment_claims
  add column if not exists expires_at timestamptz;
create index if not exists wallet_payment_claims_waiting
  on wallet_payment_claims (expires_at) where status = 'declared';

-- The price cannot move under a customer who is paying it.
create or replace function orders_price_locked_while_paying() returns trigger
language plpgsql as $$
begin
  if new.total_payable is distinct from old.total_payable
     and exists (select 1 from wallet_payment_claims c
                  where c.order_id = new.id and c.status = 'declared') then
    raise exception 'this order is being paid at % piasters and its total cannot change until it is',
      old.total_payable using errcode = '23514';
  end if;
  return new;
end $$;
create trigger orders_price_locked_while_paying
  before update of total_payable on orders
  for each row execute function orders_price_locked_while_paying();

-- Nobody works an order before the money is proven: no vendor acceptance, no
-- rider claim, no status step at all while the claim is awaiting.
create or replace function order_parts_hold_while_paying() returns trigger
language plpgsql as $$
begin
  if new.status_code is distinct from old.status_code
     and exists (select 1 from wallet_payment_claims c
                  where c.order_id = new.order_id and c.status = 'declared') then
    raise exception 'order % is waiting for its Vodafone Cash payment', new.order_id
      using errcode = '23514';
  end if;
  return new;
end $$;
create trigger order_parts_hold_while_paying
  before update of status_code on order_parts
  for each row execute function order_parts_hold_while_paying();

-- The string the customer dials, built from the two settings and the order's
-- own total. Kept here rather than in the app so the number and the shape of
-- the string are changed in one place, by Ali, and not in a release.
create or replace function wallet_ussd_string(p_price_piasters bigint)
returns text
language sql stable security definer set search_path = public, pg_temp as $$
  select replace(
           replace(coalesce(setting_text('wallet_payment_ussd_template'), '*9*7*{price}*{number}#'),
                   '{price}', trim(trailing '.' from trim(trailing '0' from to_char(p_price_piasters / 100.0, 'FM999999990.00')))),
           '{number}', coalesce(setting_text('wallet_payment_number'), ''))
$$;

revoke execute on function wallet_ussd_string(bigint) from public, anon;
grant execute on function wallet_ussd_string(bigint) to authenticated;

-- The one call the checkout screen makes, on entry and then on its own until
-- the order is paid or the wait runs out. Answers a status the screen draws,
-- never a sentence: the app owns the words (AGENTS.md rule 2).
--
--   paid      the code is this order's payment; nothing left to do
--   waiting   no message with that code has arrived yet; ask again shortly
--   used      that code already paid another order, or was dismissed
--   mismatch  the code is ours but the amount is not this order's total
--   queued    a message arrived and a person has to look at it (0238's locks)
--   expired   the wait ran out; the order is cancelled
create or replace function submit_wallet_payment(p_order_id uuid, p_code text, p_price bigint)
returns jsonb
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := (select auth.uid());
  v_order orders%rowtype;
  v_claim wallet_payment_claims%rowtype;
  v_code text := wallet_digits(p_code);
  v_msg inbound_wallet_messages%rowtype;
  v_wait numeric := coalesce(setting_num('wallet_payment_wait_min'), 15);
  v_result jsonb;
begin
  select * into v_order from orders where id = p_order_id;
  if not found then
    raise exception 'order not found' using errcode = 'P0002';
  end if;
  if not is_admin() and (v_uid is null or v_order.customer_id <> v_uid) then
    raise exception 'not your order' using errcode = '42501';
  end if;
  if v_code is null or v_code !~ '^[0-9]{6,20}$' then
    raise exception 'that is not a transaction code' using errcode = '22023';
  end if;
  if v_order.cancelled_at is not null then
    return jsonb_build_object('status', 'expired', 'orderId', v_order.id);
  end if;
  -- the price is checked, not trusted: the order's own total is the number
  if p_price is distinct from v_order.total_payable then
    return jsonb_build_object('status', 'mismatch', 'orderId', v_order.id,
                              'expectedPiasters', v_order.total_payable);
  end if;

  select * into v_claim from wallet_payment_claims where order_id = p_order_id for update;
  if found and v_claim.status = 'confirmed' then
    return jsonb_build_object('status', 'paid', 'orderId', v_order.id, 'kind', v_claim.match_kind);
  end if;
  if found and v_claim.status = 'expired' then
    return jsonb_build_object('status', 'expired', 'orderId', v_order.id);
  end if;
  if found and v_claim.expires_at is not null and v_claim.expires_at <= now() then
    return jsonb_build_object('status', 'expired', 'orderId', v_order.id);
  end if;

  -- the deadline is set once and never extended by a re-check
  insert into wallet_payment_claims as c
    (order_id, declared_reference, amount_piasters, status, expires_at)
  values (p_order_id, v_code, v_order.total_payable, 'declared',
          now() + make_interval(mins => v_wait::int))
  on conflict (order_id) do update
    set declared_reference = excluded.declared_reference,
        amount_piasters = excluded.amount_piasters,
        expires_at = coalesce(c.expires_at, excluded.expires_at)
  returning * into v_claim;

  select * into v_msg from inbound_wallet_messages m
   where m.parsed_reference = v_code and m.kind = 'incoming'
   order by coalesce(m.message_at, m.received_at, m.created_at) desc
   limit 1;

  if not found then
    -- the screen shows the USSD string to dial, so the server composes it: the
    -- number and the template are settings Ali edits, and the price is the
    -- order's own total. The app never builds the string itself.
    return jsonb_build_object('status', 'waiting', 'orderId', v_order.id,
                              'expiresAt', v_claim.expires_at,
                              'ussd', wallet_ussd_string(v_order.total_payable));
  end if;
  if v_msg.status <> 'unmatched' then
    return jsonb_build_object('status', 'used', 'orderId', v_order.id);
  end if;
  if v_msg.parsed_amount_piasters is distinct from v_order.total_payable then
    return jsonb_build_object('status', 'mismatch', 'orderId', v_order.id,
                              'expectedPiasters', v_order.total_payable);
  end if;

  v_result := match_wallet_message(v_msg.id);
  if v_result ->> 'result' = 'matched' then
    return jsonb_build_object('status', 'paid', 'orderId', v_order.id, 'kind', v_result ->> 'kind');
  end if;
  -- the balance did not chain, or more than one order claims this code: a
  -- person decides, and the queue already has the message
  return jsonb_build_object('status', 'queued', 'orderId', v_order.id, 'why', v_result ->> 'why');
end $$;

revoke execute on function submit_wallet_payment(uuid, text, bigint) from public, anon;
grant execute on function submit_wallet_payment(uuid, text, bigint) to authenticated;
