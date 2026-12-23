-- 0266: the checkout answers honestly, and only the checkout gets to ask.
--
-- QA, 21 Dec 2026, items B and C.
--
-- B. wallet_checkout_status answered offersWallet from room in a wallet alone
--    (0246:198), while the real gate is a separate field, enabled, which is off
--    by default (0247). So the function said "a wallet is offered" with the
--    feature switched off, and the admin screen's parser dropped enabled on the
--    floor. Two fixes, because either one alone leaves the trap: offersWallet now
--    includes the switch, and there is a second field, customersMayPay, whose
--    name cannot be read as anything else. The number itself is withheld while
--    the switch is off, so no screen can show a customer a wallet to pay into
--    that Ali has not opened.
--
-- C. Both reads only refused a caller with no session at all. Any signed-in
--    customer could call wallet_cap_status and get both wallet numbers with today
--    and this month's takings. That one is admin-only now (0260). This file keeps
--    the checkout's own read for customers and cuts it down to what a checkout
--    needs: which number to pay, and whether to offer it. No totals, no takings,
--    no remaining figures.
create or replace function wallet_checkout_status(p_amount bigint default null)
returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_admin boolean := is_admin();
  v_enabled boolean := coalesce(setting_bool('wallet_customer_payments_enabled'), false);
  v_day_cap bigint := coalesce(setting_num('wallet_daily_cap')::bigint, 6000000);
  v_month_cap bigint := coalesce(setting_num('wallet_monthly_cap')::bigint, 20000000);
  v_wallets jsonb;
  v_pick text;
  v_month_full boolean;
  v_some_month_full boolean;
begin
  if (select auth.uid()) is null and not v_admin then
    raise exception 'sign in to choose a payment method' using errcode = '42501';
  end if;

  with bounds as (
    select date_trunc('day', now() at time zone 'Africa/Cairo') at time zone 'Africa/Cairo' as day_start,
           date_trunc('month', now() at time zone 'Africa/Cairo') at time zone 'Africa/Cairo' as month_start
  ), w as (
    select 1 as priority, nullif(btrim(coalesce(setting_text('wallet_payment_number'), '')), '') as wallet
    union all
    select 2, nullif(btrim(coalesce(setting_text('wallet_overflow_number'), '')), '')
  ), sums as (
    select w.priority, w.wallet,
           coalesce(sum(m.parsed_amount_piasters)
                     filter (where coalesce(m.message_at, m.received_at, m.created_at) >= b.day_start), 0) as day,
           coalesce(sum(m.parsed_amount_piasters), 0) as month
      from w cross join bounds b
      left join inbound_wallet_messages m
        on (m.wallet = w.wallet or m.wallet is null)
       and m.kind = 'incoming'
       and m.parsed_amount_piasters is not null
       and coalesce(m.message_at, m.received_at, m.created_at) >= b.month_start
     where w.wallet is not null
     group by w.priority, w.wallet
  )
  select coalesce(jsonb_agg(
           -- the admin's screen shows the numbers; a customer's checkout is told
           -- which wallet to pay and whether to offer it, and nothing about what
           -- the wallet has taken
           case when v_admin then
             jsonb_build_object(
               'wallet', s.wallet,
               'priority', s.priority,
               'dayReceivedPiasters', s.day + wallet_pending_piasters(),
               'monthReceivedPiasters', s.month + wallet_pending_piasters(),
               'dayRemainingPiasters', greatest(v_day_cap - s.day - wallet_pending_piasters(), 0),
               'monthRemainingPiasters', greatest(v_month_cap - s.month - wallet_pending_piasters(), 0),
               'acceptsAmount', case when p_amount is null
                                     then s.day + wallet_pending_piasters() < v_day_cap
                                          and s.month + wallet_pending_piasters() < v_month_cap
                                     else s.day + wallet_pending_piasters() + p_amount <= v_day_cap
                                          and s.month + wallet_pending_piasters() + p_amount <= v_month_cap end,
               'acceptsMore', s.day + wallet_pending_piasters() < v_day_cap
                              and s.month + wallet_pending_piasters() < v_month_cap,
               'monthFull', s.month + wallet_pending_piasters() >= v_month_cap)
           else
             jsonb_build_object(
               'wallet', s.wallet,
               'priority', s.priority,
               'acceptsAmount', case when p_amount is null
                                     then s.day + wallet_pending_piasters() < v_day_cap
                                          and s.month + wallet_pending_piasters() < v_month_cap
                                     else s.day + wallet_pending_piasters() + p_amount <= v_day_cap
                                          and s.month + wallet_pending_piasters() + p_amount <= v_month_cap end,
               'acceptsMore', s.day + wallet_pending_piasters() < v_day_cap
                              and s.month + wallet_pending_piasters() < v_month_cap,
               'monthFull', s.month + wallet_pending_piasters() >= v_month_cap)
           end order by s.priority), '[]'::jsonb)
    into v_wallets
    from sums s;

  select (x ->> 'wallet') into v_pick
    from jsonb_array_elements(v_wallets) x
   where (x ->> 'acceptsAmount')::boolean
   order by (x ->> 'priority')::int
   limit 1;

  select coalesce(bool_and((x ->> 'monthFull')::boolean), false),
         coalesce(bool_or((x ->> 'monthFull')::boolean), false)
    into v_month_full, v_some_month_full
    from jsonb_array_elements(v_wallets) x;

  return jsonb_build_object(
    -- a wallet is only a wallet a customer may pay into when the switch is on, so
    -- the number is withheld until it is. Nothing here invites a screen to show
    -- a customer a number Ali has not opened.
    'wallet', case when v_enabled then v_pick end,
    'offersWallet', v_enabled and v_pick is not null,
    'customersMayPay', v_enabled and v_pick is not null,
    'reason', case
                when not v_enabled then 'switched_off'
                when v_pick is not null then 'ok'
                when v_month_full then 'both_full_for_month'
                -- one number is out for the month and the other only for the
                -- day: the day one comes back at midnight, and saying "both are
                -- full for the month" would be a lie in the other direction
                when v_some_month_full then 'one_out_for_month'
                else 'both_full_for_day'
              end,
    'enabled', v_enabled,
    'wallets', v_wallets);
end $$;

revoke execute on function wallet_checkout_status(bigint) from public, anon;
grant execute on function wallet_checkout_status(bigint) to authenticated;

-- C, the third one: wallet_of_message reads the configured wallet numbers and
-- was executable by public and anon. The only callers are this schema's own
-- triggers and the admin paths, which run as authenticated or service_role.
revoke execute on function wallet_of_message(text, text, smallint) from public, anon;
grant execute on function wallet_of_message(text, text, smallint) to authenticated, service_role;
