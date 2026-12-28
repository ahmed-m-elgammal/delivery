-- 0366: place_order refuses a total the customer never saw.
--
-- The cart shows the server's own quote (0079, 0167), but that quote is taken
-- when the cart opens, and nothing asks the server again at the tap. A price or
-- a fee that moves while the cart sits open is therefore charged at the tap,
-- and the customer reads the new number only on the success screen, after the
-- order exists and the kitchen has already cooked. Cash on delivery makes that
-- a dispute at the door rather than a line in a log.
--
-- So the number the customer saw travels with the order. The app sends it as
-- p_expected_total, and this function prices the cart the same way the cart
-- does, before anything is written, refusing when the two differ. The refusal
-- carries the server's own total in `detail`, so the app can say the new number
-- and let the customer decide again.
--
-- Nothing is written before the comparison passes: a refusal leaves no order
-- row and consumes no order number, which is the whole reason the check is a
-- price here rather than a comparison after the insert.
--
-- Three arities, all still working, so nothing already on a phone breaks:
--   * eight arguments (this file): the guard. p_expected_total is the total the
--     customer saw; null means no expectation, and no check.
--   * seven arguments (0352's shape, now a hand-off): no expectation, no check.
--   * six arguments (0353): the slot-less form, unchanged, which reaches the
--     seven-argument hand-off and so also carries no expectation.
--
-- The pricing is not copied here. 0352's body is exactly at the 350-line cap,
-- and a second copy would drift from the first, so the body is renamed and the
-- guard calls it: one place prices an order, and this file stays readable.

alter function public.place_order(uuid, jsonb, text, text, text, text, timestamptz)
  rename to place_order_priced;

-- the renamed body is the pricing engine, never a customer entry point: a
-- caller that could reach it directly would skip the guard above it
revoke execute on function
  public.place_order_priced(uuid, jsonb, text, text, text, text, timestamptz)
  from public;
do $close$ begin
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    revoke execute on function
      public.place_order_priced(uuid, jsonb, text, text, text, text, timestamptz)
      from authenticated;
  end if;
  if exists (select 1 from pg_roles where rolname = 'anon') then
    revoke execute on function
      public.place_order_priced(uuid, jsonb, text, text, text, text, timestamptz)
      from anon;
  end if;
end $close$;

create function public.place_order(
  p_address_id uuid,
  p_lines jsonb,
  p_promo_code text,
  p_fulfilment text,
  p_idempotency_key text,
  p_note text,
  p_scheduled_for timestamptz,
  p_expected_total bigint
) returns uuid
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $guard$
declare
  v_uid uuid := auth.uid();
  v_key text := nullif(btrim(coalesce(p_idempotency_key, '')), '');
  v_quote jsonb;
  v_promo jsonb;
  v_total bigint;
  v_priced boolean := false;
  v_order uuid;
  v_charged bigint;
begin
  -- a replayed checkout is not a new order. The row it returns was priced and
  -- accepted when it was created, and comparing it with a total from today
  -- could refuse the retry for ever and strand an order the customer cannot
  -- see. So a key that already has a request row is handed straight back.
  if p_expected_total is null
     or (v_key is not null
         and exists (select 1 from order_requests r
                      where r.customer_id = v_uid
                        and r.idempotency_key = v_key)) then
    return public.place_order_priced(
      p_address_id, p_lines, p_promo_code, p_fulfilment,
      p_idempotency_key, p_note, p_scheduled_for);
  end if;

  -- The total is computed BEFORE anything is written, with the same two calls
  -- the cart itself uses: quote_cart prices the lines and the fee (0079, 0167)
  -- and price_cart_promo prices the code against that fee (0044). That is
  -- exactly the number the app shows, and it means a refusal leaves no order
  -- row and, just as important, burns no order number: the sequence is only
  -- touched by the insert inside the pricing body, which this guard does not
  -- reach when the totals disagree.
  begin
    v_quote := quote_cart(p_address_id, p_lines, p_fulfilment);
    v_total := (v_quote ->> 'total')::bigint;
    if p_promo_code is not null and btrim(p_promo_code) <> '' then
      -- price_cart_promo does not read cart lines: it sums line_total per
      -- vendor_id (0021 and its replacements). The app sends that shape, and so
      -- does this, from the same resolver the quote and the order use. A raw
      -- {variant_id, quantity} line has no line_total, so it would price every
      -- code at zero and the guard would accept the undiscounted number and
      -- refuse the one the customer saw.
      v_promo := price_cart_promo(
        btrim(p_promo_code),
        (select coalesce(jsonb_agg(jsonb_build_object(
                  'vendor_id', l.vendor_id,
                  'line_total', l.unit_price * l.qty)), '[]'::jsonb)
           from place_order_lines(p_lines) l),
        (v_quote ->> 'delivery_fee')::bigint);
      if coalesce((v_promo ->> 'valid')::boolean, false) then
        v_total := v_total - (v_promo ->> 'discount_total')::bigint;
        v_priced := true;
      end if;
      -- an expired, exhausted or unknown code is not a moved total: v_priced
      -- stays false and the placement below raises its own promo_ code, which
      -- is what the app clears the code on. Answering total_moved here would
      -- leave the customer tapping into the same refusal for ever.
    else
      v_priced := true;
    end if;
  exception when others then
    -- the cart cannot be priced here at all: no address, a dish that ran out, a
    -- selection the item does not sell. Each of those has its own refusal and
    -- its own sentence, and the placement below raises it exactly as it did
    -- before this file, so the guard steps out of the way.
    v_priced := false;
  end;

  if v_priced and v_total is distinct from p_expected_total then
    raise exception using
      errcode = 'P0001',
      message = 'place_order:total_moved',
      detail = v_total::text;
  end if;

  v_order := public.place_order_priced(
    p_address_id, p_lines, p_promo_code, p_fulfilment,
    p_idempotency_key, p_note, p_scheduled_for);

  -- The backstop. The pre-check prices the cart in its own statement, and at
  -- READ COMMITTED each statement inside a function has its own snapshot, so a
  -- price committed between that statement and the placement is seen by the
  -- second read and not the first. The order's own total is therefore compared
  -- again, and a difference rolls the order back. That burns an order number,
  -- which is the cost of the race; the alternative is charging a number nobody
  -- compared, which is the bug this file exists to stop.
  select o.total_payable into v_charged from orders o where o.id = v_order;
  if p_expected_total is not null
     and v_charged is distinct from p_expected_total then
    raise exception using
      errcode = 'P0001',
      message = 'place_order:total_moved',
      detail = v_charged::text;
  end if;

  return v_order;
end;
$guard$;

revoke execute on function
  public.place_order(uuid, jsonb, text, text, text, text, timestamptz, bigint)
  from public;

-- the seven-argument shape stays, with no expectation and no check: a build
-- that predates this file sends exactly what it sent before
create or replace function public.place_order(
  p_address_id uuid,
  p_lines jsonb,
  p_promo_code text,
  p_fulfilment text,
  p_idempotency_key text,
  p_note text,
  p_scheduled_for timestamptz
) returns uuid
language sql
security definer
set search_path to 'public', 'pg_temp'
as $shim$
  select public.place_order(
    p_address_id, p_lines, p_promo_code, p_fulfilment,
    p_idempotency_key, p_note, p_scheduled_for, null::bigint);
$shim$;

revoke execute on function
  public.place_order(uuid, jsonb, text, text, text, text, timestamptz)
  from public;

do $grants$ begin
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    grant execute on function
      public.place_order(uuid, jsonb, text, text, text, text, timestamptz, bigint)
      to authenticated;
    grant execute on function
      public.place_order(uuid, jsonb, text, text, text, text, timestamptz)
      to authenticated;
  end if;
end $grants$;
