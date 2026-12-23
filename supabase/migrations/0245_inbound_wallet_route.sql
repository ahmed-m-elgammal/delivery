-- 0245: which reader read a wallet message, kept on the row.
--
-- Two templates are in play (an Arabic one and an English one), and a message
-- can match neither. Storing which reader read a row is what makes an unreadable
-- message visible as unreadable: without it, a payment nobody could parse looks
-- exactly like an ordinary row in the queue, and a person reading the queue has
-- to work it out from the text every time.
--
-- It also survives a parser change honestly: a row read by today's Arabic reader
-- says so, even after a later reader would read it differently, so a disagreement
-- between what we stored and what the text says can be seen rather than
-- overwritten.
--
-- 'unknown' is a first class value and not an absence: it is a message no reader
-- recognised, which is exactly the row a person needs to look at. Rows written
-- before this migration have NULL rather than 'unknown' - there is no honest way
-- to say after the fact which reader would have read them - so the queue reports
-- NULL as 'unknown' and its filter treats the two the same. That way nothing
-- written before the column existed disappears from a filter written after it.
alter table inbound_wallet_messages
  add column if not exists parse_template text
  check (parse_template is null or parse_template in ('arabic', 'english', 'unknown'));

-- the filter reads coalesce(parse_template,'unknown'), because a row written
-- before this column existed must answer an 'unknown' filter. An index on the
-- bare column would never be used by that predicate, so index the expression.
create index if not exists inbound_wallet_messages_route
  on inbound_wallet_messages ((coalesce(parse_template, 'unknown')), status);

comment on column inbound_wallet_messages.parse_template is
  'Which reader read it: arabic, english, or unknown when nobody could read it.';

-- the queue can be narrowed to one reader, so the messages nobody could read
-- can be looked at on their own. The two-argument version is dropped rather than
-- left beside this one: two overloads make a two-argument call ambiguous, and an
-- ambiguous call is a screen that cannot load its queue.
drop function if exists admin_wallet_inbound(text, int);
create or replace function admin_wallet_inbound(
  p_status text default 'unmatched',
  p_limit int default 100,
  p_template text default null)
returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_status text := coalesce(nullif(p_status, ''), 'unmatched');
  v_limit int := least(greatest(coalesce(p_limit, 100), 1), 300);
  v_template text := nullif(p_template, '');
  v_rows jsonb;
begin
  if not is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;
  if v_status not in ('unmatched', 'matched', 'dismissed') then
    raise exception 'unknown status %', v_status using errcode = '22023';
  end if;
  if v_template is not null and v_template not in ('arabic', 'english', 'unknown') then
    raise exception 'unknown template %', v_template using errcode = '22023';
  end if;

  select coalesce(jsonb_agg(row_json order by at desc), '[]'::jsonb) into v_rows
  from (
    select
      coalesce(m.message_at, m.received_at, m.created_at) as at,
      jsonb_build_object(
        'id', m.id,
        'deviceId', m.device_id,
        'messageId', m.message_id,
        'kind', m.kind,
        'template', coalesce(m.parse_template, 'unknown'),
        'senderId', m.sender_id,
        'rawText', m.raw_text,
        'receivedAt', m.received_at,
        'messageAt', m.message_at,
        'parseStatus', m.parse_status,
        'parseNotes', m.parse_notes,
        'amountPiasters', m.parsed_amount_piasters,
        'payerWallet', m.parsed_payer_wallet,
        'payerName', m.parsed_payer_name,
        'payeeWallet', m.payee_wallet,
        'balancePiasters', m.parsed_balance_piasters,
        'reference', m.parsed_reference,
        'chain', wallet_balance_chain(m.id),
        'status', m.status,
        'matchKind', m.match_kind,
        'matchedOrderId', m.matched_order_id,
        'matchedOrderCode', case when m.matched_order_id is null then null
                                 else order_code(m.matched_order_id) end,
        'matchedAt', m.matched_at,
        'dismissedReason', m.dismissed_reason,
        'createdAt', m.created_at) as row_json
    from inbound_wallet_messages m
    where m.status = v_status
      and (v_template is null or coalesce(m.parse_template, 'unknown') = v_template)
    order by coalesce(m.message_at, m.received_at, m.created_at) desc
    limit v_limit
  ) rows;

  return jsonb_build_object('status', v_status, 'template', v_template, 'rows', v_rows);
end $$;

revoke execute on function admin_wallet_inbound(text, int, text) from public, anon;
grant execute on function admin_wallet_inbound(text, int, text) to authenticated;
