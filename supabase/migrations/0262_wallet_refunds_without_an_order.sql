-- 0262: money that arrived for no live order is a refund owed, not a queue row.
--
-- QA, 21 Dec 2026, the third and fourth money bugs. A transfer can land when
-- nothing is waiting for it: the customer cancelled, the wait expired and the
-- sweep cancelled the order, they sent the wrong amount, or the SMS arrived after
-- the deadline. The matcher answers no_candidate and the ledger calls the row
-- 'waiting', which reads as nobody claimed it - the opposite of the truth.
--
-- So the message carries the refund itself: owed, then returned, and traced to the
-- order its code names. A list Ali cannot clear is a list he stops reading.
alter table inbound_wallet_messages
  add column if not exists refund_owed_at timestamptz,
  add column if not exists refunded_at timestamptz,
  add column if not exists refunded_by uuid references users (id),
  add column if not exists refund_note text,
  -- which order the money was meant for, when that can be told: the late payment
  -- is a message whose code matches a claim that had already expired
  add column if not exists refund_order_id uuid references orders (id);

comment on column inbound_wallet_messages.refund_owed_at is
  'Money arrived that no order can take: the wallet is holding it and it is owed back. Set where the match is decided, cleared by refunded_at when it has been sent.';
comment on column inbound_wallet_messages.refunded_at is
  'When the money was sent back, so the refund list can be cleared.';

create index if not exists inbound_wallet_messages_refund_owed
  on inbound_wallet_messages (refund_owed_at) where refund_owed_at is not null;

-- One place decides a message is money we hold for nobody: read completely, still
-- unmatched, and only when no live order can take it. A message queued for a
-- person is not a refund yet.
create or replace function wallet_message_refund_owed(p_message_id uuid) returns boolean
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  m inbound_wallet_messages%rowtype;
  v_order uuid;
begin
  select * into m from inbound_wallet_messages where id = p_message_id for update;
  if not found then
    return false;
  end if;
  if m.status <> 'unmatched' or m.kind <> 'incoming' or m.parse_status <> 'parsed'
     or m.parsed_amount_piasters is null or m.parsed_amount_piasters <= 0 then
    return false;
  end if;
  if m.refund_owed_at is not null then
    return true;
  end if;

  -- the late payment: the customer transferred before the deadline and the SMS
  -- arrived after it, so the claim expired and its order was cancelled before
  -- the message landed. The code still names the order, which is what makes this
  -- a refund Ali can trace rather than money from nobody.
  select c.order_id into v_order
    from wallet_payment_claims c
   where c.status in ('expired', 'cancelled')
     and case when m.parsed_reference is not null
              then c.declared_reference = m.parsed_reference
              else c.declared_payer_wallet = m.parsed_payer_wallet
                   and c.amount_piasters = m.parsed_amount_piasters end
   order by c.expires_at desc nulls last
   limit 1;

  -- money that is merely early is not a refund: the customer may still declare
  -- the payment for a live order, and the flag would clear again the moment it
  -- matched. Only money that can no longer be a payment for anything counts: it
  -- names an order that is over, or it has been waiting longer than an order
  -- waits.
  if v_order is null
     and coalesce(m.message_at, m.received_at, m.created_at)
         > now() - make_interval(mins => coalesce(setting_num('wallet_payment_wait_min')::int, 15)) then
    return false;
  end if;

  update inbound_wallet_messages
     set refund_owed_at = now(), refund_order_id = v_order
   where id = m.id;
  return true;
end $$;

revoke execute on function wallet_message_refund_owed(uuid) from public, anon, authenticated;
grant execute on function wallet_message_refund_owed(uuid) to service_role;

-- A message that was money owed back and then finds its order is a payment, not
-- a refund: the customer who declared after paying is the ordinary case. The
-- match itself is what changes the fact, so the flag is cleared where the match
-- is recorded and nowhere else.
create or replace function wallet_message_refund_cleared_by_match() returns trigger
language plpgsql as $$
begin
  -- a refunded message keeps its flag: the money is back in the customer's
  -- balance (0282). The match paths refuse such a message outright.
  if new.status = 'matched' and new.refunded_at is null then
    new.refund_owed_at := null;
  end if;
  return new;
end $$;

create trigger inbound_wallet_messages_refund_cleared
  before update on inbound_wallet_messages
  for each row execute function wallet_message_refund_cleared_by_match();

-- The webhook's batch call, unchanged except that a transfer with nothing to pay
-- for is recorded as owed back at the moment the decision is made. The single
-- message function is left exactly as 0238 wrote it: the decision itself does
-- not change, only what is recorded about the money afterwards.
create or replace function match_wallet_messages(p_ids uuid[])
returns jsonb
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_id uuid;
  v_one jsonb;
  v_out jsonb := '[]'::jsonb;
begin
  foreach v_id in array coalesce(p_ids, array[]::uuid[]) loop
    v_one := match_wallet_message(v_id);
    if v_one ->> 'why' = 'no_candidate' then
      perform wallet_message_refund_owed(v_id);
    end if;
    v_out := v_out || jsonb_build_array(v_one);
  end loop;
  return jsonb_build_object('decisions', v_out);
end $$;

revoke execute on function match_wallet_messages(uuid[]) from public, anon, authenticated;
grant execute on function match_wallet_messages(uuid[]) to service_role;

-- An admin says: I have sent this one back, like the claim's admin_wallet_refund_done.
create or replace function admin_wallet_message_refund_done(p_message_id uuid, p_note text default null)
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
  if m.refund_owed_at is null then
    raise exception 'nothing is owed on this message' using errcode = '22023';
  end if;
  if m.refunded_at is not null then
    return jsonb_build_object('ok', true, 'already', true, 'refundedAt', m.refunded_at);
  end if;

  update inbound_wallet_messages
     set refunded_at = now(), refunded_by = (select auth.uid()),
         refund_note = nullif(btrim(coalesce(p_note, '')), '')
   where id = p_message_id;

  return jsonb_build_object('ok', true, 'messageId', p_message_id);
end $$;

revoke execute on function admin_wallet_message_refund_done(uuid, text) from public, anon;
grant execute on function admin_wallet_message_refund_done(uuid, text) to authenticated;

-- The refund list, now both kinds of money: a claim that was paid and then lost
-- its order, and a transfer that never had one. One list, because Ali is asking
-- one question - what do I still owe back.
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
    select jsonb_agg(row_json order by owed_at desc, coalesce(row_json ->> 'claimId', row_json ->> 'messageId') desc)
      from (
        select x.owed_at, x.row_json
          from (
            select c.refund_owed_at as owed_at, c.refunded_at,
                   jsonb_build_object(
                     'source', 'claim',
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
                     'payerWallet', m.parsed_payer_wallet) as row_json
              from wallet_payment_claims c
              join orders o on o.id = c.order_id
              left join inbound_wallet_messages m on m.id = c.inbound_message_id
             where c.refund_owed_at is not null
            union all
            select m.refund_owed_at, m.refunded_at,
                   jsonb_build_object(
                     'source', 'message',
                     'claimId', null,
                     'orderId', coalesce(m.refund_order_id, m.matched_order_id),
                     'orderCode', case when coalesce(m.refund_order_id, m.matched_order_id) is null then null
                                       else order_code(coalesce(m.refund_order_id, m.matched_order_id)) end,
                     'amountPiasters', m.parsed_amount_piasters,
                     'confirmedAt', null,
                     'cancelledAt', o.cancelled_at,
                     'refundOwedAt', m.refund_owed_at,
                     'refundedAt', m.refunded_at,
                     'refundNote', m.refund_note,
                     'messageId', m.id,
                     'reference', m.parsed_reference,
                     'payerWallet', m.parsed_payer_wallet) as row_json
              from inbound_wallet_messages m
              left join orders o on o.id = coalesce(m.refund_order_id, m.matched_order_id)
             where m.refund_owed_at is not null
          ) x
         where not coalesce(p_open_only, true) or x.refunded_at is null
         order by x.owed_at desc, coalesce(x.row_json ->> 'claimId', x.row_json ->> 'messageId') desc
         limit v_limit
      ) y), '[]'::jsonb));
end $$;

revoke execute on function admin_wallet_refunds(int, boolean) from public, anon;
grant execute on function admin_wallet_refunds(int, boolean) to authenticated;

-- The ledger's outcome, from 0246, with one branch added: a message that is
-- money owed back says so, instead of 'waiting', which reads as nobody claimed
-- it. The rest of the function is 0246's, unchanged.
-- The ledger's outcome, from the branch's 0252: the same four-argument signature
-- the admin screen calls, so it is replaced, never added beside.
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
          -- money we are holding for nobody: Ali owes it back, which is not the
          -- same as a row nobody has looked at yet
          when m.refund_owed_at is not null then 'refund'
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
      select jsonb_agg(row_json order by at desc, row_json ->> 'id' desc)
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
           order by r.at desc, r.id desc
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

