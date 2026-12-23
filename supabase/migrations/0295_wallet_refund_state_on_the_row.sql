-- 0295: the ledger row says whether a refund is still owed or was handed back,
-- and what the admin wrote when he cleared it.
--
-- 0260 gave the claim its refund and 0262 gave the message its own, and each has
-- its own admin function to clear it, but nothing read that state back to the
-- screen. A refund row looked exactly the same before and after Ali sent the
-- money, so the list never cleared: the same transfer got paid twice, or never.
--
-- One row carries both kinds, because the screen shows one table. A matched
-- payment whose order then died is owed against its claim (0260); money that
-- arrived for no order at all is owed against the message itself (0262). The row
-- says when it became owed, when it was handed back, and which record the admin
-- function has to be called with, so the screen never has to work that out.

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
      c.id as refund_claim_id,
      c.refund_owed_at as claim_refund_owed_at,
      c.refunded_at as claim_refunded_at,
      c.refund_note as claim_refund_note,
      coalesce(m.parse_template, 'unknown') as template,
      coalesce(m.message_at, m.received_at, m.created_at) as at,
      case
        -- A payment whose order died is money in the wallet and nobody's order:
        -- a refund owed, and the ledger has to say so. The claim's own
        -- refund_owed_at is the test, not orders.cancelled_at: a vendor refusal
        -- (0260) ends an order without touching cancelled_at, and that is the
        -- commonest way an order ends, so those rows read 'matched' while the
        -- money was owed back and the row offered no way to clear it.
        when c.refund_owed_at is not null then 'refund'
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
    -- one claim per order (0238), so this cannot double a row
    left join wallet_payment_claims c on c.order_id = m.matched_order_id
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
              'refundOwedAt', coalesce(r.refund_owed_at, r.claim_refund_owed_at),
              'refundedAt', coalesce(r.refunded_at, r.claim_refunded_at),
              'refundClaimId', r.refund_claim_id,
              -- what the admin typed when he cleared it. Without this the screen
              -- says "paid into his balance" for a refund he actually sent as
              -- cash, which is the screen asserting the wrong channel about
              -- money that moved. The claim's note and the message's note are the
              -- same fact recorded on whichever row carried the refund.
              'refundNote', coalesce(r.refund_note, r.claim_refund_note),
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
