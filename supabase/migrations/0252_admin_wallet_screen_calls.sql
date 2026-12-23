-- 0252: what the admin wallet screen needs from the server and could not ask.
--
-- Three holes the QA pass found, all of them the screen's and none of them the
-- matcher's. Nothing here moves money: every function reads, or puts a row back
-- where a person found it.
--
-- 1. THE LEDGER WAS ONE PAGE OF A HUNDRED, WITH NO TOTAL. admin_wallet_inbound
--    (0246) took a limit and said nothing about how much it was not showing, so
--    a hundred messages was indistinguishable from a hundred and forty. Ali
--    reconciles this list against the gateway; a list that quietly stops is the
--    one thing it cannot be. The offset and the count are added here, and the
--    three-argument form is dropped rather than left beside it, because two
--    overloads make a named call ambiguous ("function is not unique") and that
--    failure would land on the screen, not on a test.
--
-- 2. ATTACH COULD NOT FIND THE ORDER. The sheet pre-filled the search with the
--    transaction code, and admin_orders_search matches an order code, a
--    customer name and a phone (0136) - never a transaction code, which belongs
--    to the message and not to the order. So the first search always found
--    nothing, and the next thing an admin does with an empty result is dismiss a
--    real payment. admin_wallet_order_candidates answers the question the sheet
--    is actually asking: which orders could this message be paying? Same amount,
--    not cancelled, not already paid, nearest in time to the message.
--
-- 3. A DISMISSAL COULD NOT BE UNDONE, AND A GIVE-UP COULD NOT BE RETRIED.
--    Dismissing refuses a matched message but accepts any other row, and one
--    wrong click takes a real payment out of the queue for good. The screen now
--    asks first and names the amount and the sender; this function is the way
--    back when the answer was still wrong. admin_retry_wallet_sms puts a send
--    that gave up after three attempts back in the outbox and runs the sweep
--    once, so the admin sees the outcome instead of waiting for a minute that
--    may already have passed.

drop function if exists admin_wallet_inbound(text, int, text);

create or replace function admin_wallet_inbound(
  p_outcome text default null,
  p_limit int default 100,
  p_template text default null,
  p_offset int default 0)
returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_outcome text := nullif(p_outcome, '');
  v_limit int := least(greatest(coalesce(p_limit, 100), 1), 300);
  v_template text := nullif(p_template, '');
  v_offset int := greatest(coalesce(p_offset, 0), 0);
  v_main text := nullif(btrim(coalesce(setting_text('wallet_payment_number'), '')), '');
  v_overflow text := nullif(btrim(coalesce(setting_text('wallet_overflow_number'), '')), '');
  v_total bigint := 0;
  v_rows jsonb;
begin
  if not is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;
  if v_outcome is not null
     and v_outcome not in ('matched', 'unmatched', 'duplicate', 'waiting', 'outgoing', 'dismissed', 'refund') then
    raise exception 'unknown outcome %', v_outcome using errcode = '22023';
  end if;
  if v_template is not null and v_template not in ('arabic', 'english', 'unknown') then
    raise exception 'unknown template %', v_template using errcode = '22023';
  end if;

  -- The outcome is decided once, in `derived`, so the count and the page are
  -- counting and showing the same rows. The count is over everything the filter
  -- matched, not over the page: "100 of 240" is the sentence the screen needs.
  with derived as (
    select
      m.*,
      coalesce(m.parse_template, 'unknown') as template,
      coalesce(m.message_at, m.received_at, m.created_at) as at,
      case
        -- a payment whose order was then cancelled is money in the wallet and
        -- nobody's order: a refund owed, and the ledger has to say so
        when m.status = 'matched' and exists (
          select 1 from orders o where o.id = m.matched_order_id and o.cancelled_at is not null)
          then 'refund'
        when m.status = 'matched' then 'matched'
        when m.status = 'dismissed' then 'dismissed'
        when m.kind = 'outgoing' then 'outgoing'
        when m.parsed_reference is not null and exists (
          select 1 from inbound_wallet_messages d
           where d.parsed_reference = m.parsed_reference and d.status = 'matched' and d.id <> m.id)
          then 'duplicate'
        when m.parse_status = 'parsed' then 'waiting'
        else 'unmatched'
      end as outcome
    from inbound_wallet_messages m
  ), filtered as (
    select * from derived r
     where (v_outcome is null or r.outcome = v_outcome)
       and (v_template is null or r.template = v_template)
  )
  select
    (select count(*) from filtered),
    coalesce((
      select jsonb_agg(row_json order by at desc)
        from (
          select
            r.at,
            jsonb_build_object(
              'id', r.id,
              'deviceId', r.device_id,
              'messageId', r.message_id,
              'kind', r.kind,
              'template', r.template,
              'senderId', r.sender_id,
              'rawText', r.raw_text,
              'receivedAt', r.received_at,
              'messageAt', r.message_at,
              'parseStatus', r.parse_status,
              'parseNotes', r.parse_notes,
              'amountPiasters', r.parsed_amount_piasters,
              'payerWallet', r.parsed_payer_wallet,
              'payerName', r.parsed_payer_name,
              'payeeWallet', r.payee_wallet,
              'wallet', r.wallet,
              'walletUnconfigured', r.wallet is not null
                                     and r.wallet is distinct from v_main
                                     and r.wallet is distinct from v_overflow,
              'simNumber', r.sim_number,
              'recipientWallet', r.recipient_wallet,
              'balancePiasters', r.parsed_balance_piasters,
              'reference', r.parsed_reference,
              'outcome', r.outcome,
              'status', r.status,
              'matchKind', r.match_kind,
              'matchedOrderId', r.matched_order_id,
              'matchedOrderCode', case when r.matched_order_id is null then null
                                       else order_code(r.matched_order_id) end,
              'matchedAt', r.matched_at,
              'dismissedReason', r.dismissed_reason,
              'createdAt', r.created_at) as row_json
            from filtered r
           order by r.at desc
           offset v_offset
           limit v_limit
        ) page
    ), '[]'::jsonb)
  into v_total, v_rows;

  return jsonb_build_object(
    'outcome', v_outcome,
    'template', v_template,
    'offset', v_offset,
    'total', v_total,
    'rows', v_rows);
end $$;

revoke execute on function admin_wallet_inbound(text, int, text, int) from public, anon;
grant execute on function admin_wallet_inbound(text, int, text, int) to authenticated;

-- Which orders this message could be paying. The same shape admin_orders_search
-- returns, so the sheet reads both answers with one parser.
--
-- The amount is the only hard filter, and it is the right one: admin_attach
-- refuses a message whose amount is not the order's (0239), so an order of
-- another amount is not a candidate, it is a refusal waiting to happen. What is
-- left is ordered by how close the order was placed to the message, because a
-- payment follows its order by minutes and not by days.
create or replace function admin_wallet_order_candidates(p_message_id uuid, p_limit int default 8)
returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  m inbound_wallet_messages%rowtype;
  v_limit int := least(greatest(coalesce(p_limit, 8), 1), 20);
  v_at timestamptz;
  v_rows jsonb;
begin
  if not is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;

  select * into m from inbound_wallet_messages where id = p_message_id;
  if not found then
    raise exception 'message not found' using errcode = 'P0002';
  end if;
  if m.parsed_amount_piasters is null then
    return jsonb_build_object('amountPiasters', null, 'rows', '[]'::jsonb);
  end if;
  v_at := coalesce(m.message_at, m.received_at, m.created_at, now());

  select coalesce(jsonb_agg(row_json order by dist, placed_at desc), '[]'::jsonb) into v_rows
  from (
    select
      o.placed_at,
      abs(extract(epoch from (o.placed_at - v_at))) as dist,
      jsonb_build_object(
        'id', o.id,
        'code', order_code(o.id),
        'totalPiasters', o.total_payable,
        'statusCode', o.derived_status,
        'placedAt', o.placed_at) as row_json
    from orders o
    where o.total_payable = m.parsed_amount_piasters
      and o.cancelled_at is null
      -- a delivered or refused order cannot take a payment: attaching one is
      -- the "paid twice, once at the door" case from the other side
      and coalesce(o.derived_status, 'placed')
          not in ('delivered', 'collected', 'cancelled', 'rejected')
      and not exists (select 1 from wallet_payment_claims c
                       where c.order_id = o.id and c.status = 'confirmed')
      and not exists (select 1 from inbound_wallet_messages x
                       where x.matched_order_id = o.id and x.status = 'matched')
    order by abs(extract(epoch from (o.placed_at - v_at))), o.placed_at desc
    limit v_limit
  ) q;

  return jsonb_build_object('amountPiasters', m.parsed_amount_piasters, 'rows', v_rows);
end $$;

revoke execute on function admin_wallet_order_candidates(uuid, int) from public, anon;
grant execute on function admin_wallet_order_candidates(uuid, int) to authenticated;

-- The way back from a wrong dismissal. Only a dismissed message: a matched one
-- is the proof of a payment and unwinding that is a refund decision, not an
-- undo. The row keeps its history through settings-style triggers nowhere, so
-- the reason it was dismissed is cleared with it - the ledger shows it back in
-- the queue, which is the state an admin meant to leave it in.
create or replace function admin_restore_wallet_message(p_message_id uuid)
returns jsonb
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  m inbound_wallet_messages%rowtype;
begin
  if not is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;

  select * into m from inbound_wallet_messages where id = p_message_id for update;
  if not found then
    raise exception 'message not found' using errcode = 'P0002';
  end if;
  if m.status <> 'dismissed' then
    raise exception 'this message is not dismissed' using errcode = '22023';
  end if;

  update inbound_wallet_messages
     set status = 'unmatched', dismissed_by = null, dismissed_reason = null
   where id = m.id;

  return jsonb_build_object('ok', true, 'message_id', m.id);
end $$;

revoke execute on function admin_restore_wallet_message(uuid) from public, anon;
grant execute on function admin_restore_wallet_message(uuid) to authenticated;

-- A send that gave up is not the customer's fault and not the end of it. The
-- sweep only retries a failed row while it has attempts left (0244), so a row
-- at three is stuck until somebody puts it back. That somebody is Ali, from the
-- screen; this puts the row back and runs the sweep once so he sees the answer
-- now rather than on the next minute's tick.
create or replace function admin_retry_wallet_sms(p_id uuid)
returns jsonb
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  s wallet_payment_sms%rowtype;
begin
  if not is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;

  select * into s from wallet_payment_sms where id = p_id for update;
  if not found then
    raise exception 'send not found' using errcode = 'P0002';
  end if;
  if s.state = 'sent' then
    raise exception 'this message already went out' using errcode = '22023';
  end if;
  if s.phone is null then
    raise exception 'this send has no phone number on the order' using errcode = '22023';
  end if;

  update wallet_payment_sms
     set state = 'pending', attempts = 0, last_error = null
   where id = s.id;

  perform sweep_wallet_payment_sms();

  select * into s from wallet_payment_sms where id = p_id;
  return jsonb_build_object('ok', true, 'id', s.id, 'state', s.state,
                            'attempts', s.attempts, 'lastError', s.last_error);
end $$;

revoke execute on function admin_retry_wallet_sms(uuid) from public, anon;
grant execute on function admin_retry_wallet_sms(uuid) to authenticated;
