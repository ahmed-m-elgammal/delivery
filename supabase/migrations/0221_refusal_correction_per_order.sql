-- 0221: a correction corrects the money its own decision posted, and no other
-- decision's.
--
-- The bug 0216 shipped. The delivery fee, its commission and the rider's trip
-- are charged once per ORDER, by whichever refused part ledgers first (0213:
-- order_fee_ledgered, and the order-wide rider_earning check), while 0214 stamps
-- fee_piasters on every refused part whether or not anything was charged for it.
-- 0216 built its corrected target from that stamped figure and subtracted only
-- the rows carrying the part's own outcome_id, so on the second refused part of
-- a multi-part order "already charged" read zero and the delta came out as the
-- whole amount. Two consequences, both real:
--
--   1. the fee payer left on the customer: the delta inserted a second forward
--      refusal_fee for the order, and ledger_entries_refusal_fee_once_per_order
--      raised 23505. On a two-shop order the most ordinary correction could not
--      be made at all, and the dashboard showed a duplicate key.
--   2. the fee moved off the customer: no refusal_fee was attempted, so it
--      succeeded, and the rider_earning delta posted another -v_earning on the
--      second part. ledger_entries_once_per_part keys on the part, so a
--      different part let it land: a second DEBIT to the rider (0213 writes the
--      earning negative), silent, with the audit row describing a correction of
--      one part.
--
-- The shape chosen, of the two the review named: the delta skips a cost line
-- this decision never posted. The alternative - computing the three lines
-- against the order's rows on both sides - also fixes both consequences, and it
-- was rejected because it lets a correction of one part reverse money a
-- different part's decision posted, which is not what the admin asked for and
-- not what the audit row says.
--
-- What this fixes, exactly. The reason-only correction - the ordinary one, on
-- the second part of a multi-part order - now leaves the order's fee, its
-- commission and the rider's trip entirely alone, so both consequences above are
-- gone: no second forward refusal_fee, and no second debit to the rider. The
-- per-order lines are corrected only by the decision holding them, found from
-- the rows that decision wrote, and the per-part food is corrected exactly as
-- before.
--
-- What it does not fix, and must not be read as fixing. A correction that moves
-- the fee off the customer still reverses the order's fee row while leaving that
-- forward row in the ledger with reverses_entry_id null - the ledger is
-- append-only - so the order's fee nets to zero, order_fee_ledgered says it is
-- chargeable again, and the next refused part of that order fails on
-- ledger_entries_refusal_fee_once_per_order: the refusal rolls back and the
-- rider at the door cannot record it. That is the disagreement between
-- order_fee_ledgered's net and 0218's row-existence index. It predates this
-- migration and is tracked on its own lane; nothing here changes it either way.
--
-- The failure direction is deliberate: if the evidence of a posted line cannot
-- be read, the correction under-corrects and leaves the charge where it is. It
-- never posts a second one.
--
-- Nothing here touches 0218's indexes, the forward writer, or the app.

create or replace function admin_change_outcome(
  p_part_id uuid,
  p_reason_code text,
  p_payer_fee text default null,
  p_payer_food text default null,
  p_payer_returnable text default null,
  p_note text default null
) returns jsonb
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := admin_orders_guard();
  v_old part_outcomes%rowtype;
  v_order orders%rowtype;
  v_order_id uuid;
  v_reason refusal_reasons%rowtype;
  v_rider uuid;
  v_fee_payer text;
  v_food_payer text;
  v_ret_payer text;
  v_note text := nullif(btrim(coalesce(p_note, '')), '');
  v_commission bigint;
  v_earning bigint;
  -- whether this decision is the one holding the order's fee and the rider's
  -- trip, which are charged once per order (0213)
  v_fee_here boolean;
  v_earning_here boolean;
  v_rows int := 0;
  v_moved jsonb;
  v_not_posted jsonb;
begin
  if v_note is not null and length(v_note) > 200 then
    raise exception using errcode = 'P0001', message = 'outcome:note_too_long';
  end if;
  select * into v_reason from refusal_reasons where code = p_reason_code;
  if not found then
    raise exception using errcode = 'P0001', message = 'outcome:unknown_reason';
  end if;
  if not ('admin' = any (v_reason.actors)) then
    raise exception using errcode = 'P0001', message = 'outcome:reason_not_allowed';
  end if;
  if p_payer_fee is not null
     and not exists (select 1 from refusal_payers where code = p_payer_fee) then
    raise exception using errcode = 'P0001', message = 'refusal_policy:unknown_payer';
  end if;
  if p_payer_food is not null
     and not exists (select 1 from refusal_payers where code = p_payer_food) then
    raise exception using errcode = 'P0001', message = 'refusal_policy:unknown_payer';
  end if;
  if p_payer_returnable is not null
     and not exists (select 1 from refusal_payers where code = p_payer_returnable) then
    raise exception using errcode = 'P0001', message = 'refusal_policy:unknown_payer';
  end if;

  -- order then part, the order every order-level writer uses (0106)
  select order_id into v_order_id from order_parts where id = p_part_id;
  if v_order_id is null then
    raise exception using errcode = 'P0001', message = 'outcome:part_not_found';
  end if;
  perform 1 from orders where id = v_order_id for update;
  select * into v_order from orders where id = v_order_id;
  select * into v_old from part_outcomes where part_id = p_part_id;
  if not found then
    raise exception using errcode = 'P0001', message = 'outcome:not_recorded';
  end if;
  if v_old.outcome <> 'refused' then
    raise exception using errcode = 'P0001', message = 'outcome:not_changeable';
  end if;
  select rider_id into v_rider from order_parts where id = p_part_id;

  v_fee_payer := coalesce(p_payer_fee,
    refusal_payer_for(p_reason_code, 'delivery_fee', 'any'), 'customer');
  v_food_payer := coalesce(p_payer_food,
    refusal_payer_for(p_reason_code, 'food', 'non_returnable'), 'customer');
  v_ret_payer := coalesce(p_payer_returnable,
    refusal_payer_for(p_reason_code, 'food', 'returnable'));

  v_commission := calc_commission(v_order.delivery_fee_total,
    coalesce((v_order.settings_snapshot ->> 'commission_pct')::numeric,
             setting_num('commission_pct')));
  v_earning := v_order.delivery_fee_total - v_commission;

  -- Which of the order-level lines this decision holds. Read from the rows it
  -- wrote, not from fee_piasters, which is stamped on every refusal whether or
  -- not it was charged. The rider-borne fee is an `adjustment` row, the same
  -- (part, entry type, account) a rider-borne food line uses, and 0213 names it
  -- in the note; if that note is ever reworded this reads false and the
  -- correction leaves the fee alone instead of charging it twice.
  v_fee_here := exists (select 1 from ledger_entries
                         where outcome_id = v_old.id
                           and entry_type in ('refusal_fee', 'platform_fee'))
                or exists (select 1 from ledger_entries
                            where outcome_id = v_old.id
                              and entry_type = 'adjustment'
                              and note = 'refusal fee borne by the rider');
  v_earning_here := exists (select 1 from ledger_entries
                             where outcome_id = v_old.id
                               and entry_type = 'rider_earning');
  -- and only while no other decision on the order is holding a live charge of
  -- the same line: 0213's once-per-order rule can be re-opened by a reversal,
  -- and a later part's refusal then posts its own, which is that part's to
  -- correct. Posting beside it here is how an order ends up paying a fee twice.
  if v_fee_here then
    v_fee_here := not exists (select 1 from ledger_entries
                               where order_id = v_old.order_id
                                 and entry_type = 'refusal_fee'
                                 and reverses_entry_id is null
                                 and outcome_id is distinct from v_old.id);
  end if;
  if v_earning_here then
    v_earning_here := not exists (select 1 from ledger_entries
                                   where order_id = v_old.order_id
                                     and entry_type = 'rider_earning'
                                     and reverses_entry_id is null
                                     and outcome_id is distinct from v_old.id);
  end if;
  v_not_posted := to_jsonb(array_remove(array[
    case when not v_fee_here then 'delivery_fee' end,
    case when not v_earning_here then 'rider_earning' end], null));

  -- What the corrected decision should have charged, per account and cost line.
  -- Aggregated before the join, on purpose: the food arrives as two rows per
  -- account - the non-returnable amount and the returnable one - and joining
  -- those two to the single charged row fans out, so every food delta came out
  -- as target minus twice what was charged. One row per key, then the join.
  with target_raw(account_type, account_id, entry_type, amount) as (
    select * from (values
      ('customer', v_order.customer_id, 'refusal_fee',
       case when v_fee_here and v_fee_payer = 'customer'
            then v_old.fee_piasters else 0 end),
      ('platform', platform_account_id(), 'platform_fee',
       case when v_fee_here and v_fee_payer = 'customer'
            then v_commission else 0 end),
      ('rider', v_rider, 'adjustment',
       case when v_fee_here and v_fee_payer = 'rider'
            then v_old.fee_piasters else 0 end),
      ('vendor', (select vendor_id from order_parts where id = p_part_id),
       'refusal_food_due',
       case when v_food_payer in ('customer', 'platform', 'rider')
            then v_old.food_piasters else 0 end),
      ('customer', v_order.customer_id, 'refusal_food_due',
       case when v_food_payer = 'customer' then v_old.food_piasters else 0 end),
      -- the platform's own cost, negative as the forward writer writes it
      ('platform', platform_account_id(), 'refusal_food_due',
       case when v_food_payer = 'platform' then -v_old.food_piasters else 0 end),
      ('rider', v_rider, 'adjustment',
       case when v_food_payer = 'rider' then v_old.food_piasters else 0 end),
      ('vendor', (select vendor_id from order_parts where id = p_part_id),
       'refusal_food_due',
       case when v_ret_payer in ('customer', 'platform', 'rider')
            then v_old.returnable_piasters else 0 end),
      ('customer', v_order.customer_id, 'refusal_food_due',
       case when v_ret_payer = 'customer' then v_old.returnable_piasters else 0 end),
      ('platform', platform_account_id(), 'refusal_food_due',
       case when v_ret_payer = 'platform' then -v_old.returnable_piasters else 0 end),
      ('rider', v_rider, 'adjustment',
       case when v_ret_payer = 'rider' then v_old.returnable_piasters else 0 end),
      ('rider', v_rider, 'rider_earning',
       case when v_earning_here and v_food_payer <> 'rider'
                 and v_ret_payer is distinct from 'rider'
            then -v_earning else 0 end)
    ) t(account_type, account_id, entry_type, amount)
    where account_id is not null
  ),
  target as (
    select account_type, account_id, entry_type, sum(amount) as amount
      from target_raw
     group by 1, 2, 3
  ),
  now_charged as (
    select account_type, account_id, entry_type, coalesce(sum(amount), 0) as amount
      from ledger_entries
     where outcome_id = v_old.id
     group by 1, 2, 3
  ),
  delta as (
    select t.account_type, t.account_id, t.entry_type,
           t.amount - coalesce(n.amount, 0) as amount
      from target t
      left join now_charged n
        on n.account_type = t.account_type and n.account_id = t.account_id
       and n.entry_type = t.entry_type
  ),
  posted as (
    insert into ledger_entries
      (account_type, account_id, order_id, part_id, entry_type, amount,
       reverses_entry_id, note, outcome_id, created_by)
    select d.account_type, d.account_id, v_old.order_id, p_part_id,
           d.entry_type, d.amount,
           -- the forward row this delta adjusts, so it sits outside 0218's
           -- forward-charge indexes; null only when that cost line is new
           (select min(le.id) from ledger_entries le
             where le.outcome_id = v_old.id
               and le.entry_type = d.entry_type
               and le.account_type = d.account_type
               and le.reverses_entry_id is null),
           'refusal correction delta', v_old.id, v_uid
      from delta d
     where d.amount <> 0
    returning account_type, entry_type, amount
  )
  select coalesce(jsonb_agg(jsonb_build_object(
           'account', account_type, 'entry_type', entry_type,
           'amount', amount)), '[]'::jsonb)
    into v_moved
    from posted;
  v_rows := jsonb_array_length(v_moved);

  -- the decision, corrected in place; no money is written by this update
  update part_outcomes
     set reason_code = p_reason_code, actor_id = v_uid, actor_role = 'admin',
         payer_fee = v_fee_payer, payer_food = v_food_payer,
         payer_returnable = v_ret_payer
   where id = v_old.id;

  update refusals set reason_code = p_reason_code where outcome_id = v_old.id;

  -- the audit row answers "what did this correction cost us" on its own, and
  -- names the order-level lines this part never held, so a payer the ledger did
  -- not follow is readable here rather than looking like a lost correction
  insert into audit_log (actor_id, action, table_name, row_id, diff)
  values (v_uid, 'admin_change_outcome', 'part_outcomes', v_old.id::text,
          jsonb_build_object('part_id', p_part_id, 'order_id', v_old.order_id,
                             'old_reason', v_old.reason_code,
                             'new_reason', p_reason_code,
                             'old_payers', jsonb_build_array(v_old.payer_fee,
                               v_old.payer_food, v_old.payer_returnable),
                             'new_payers', jsonb_build_array(v_fee_payer,
                               v_food_payer, v_ret_payer),
                             'order_lines_not_posted', v_not_posted,
                             'money_moved', v_moved,
                             'note', v_note));

  return jsonb_build_object('outcome_id', v_old.id, 'part_id', p_part_id,
                            'reason', p_reason_code,
                            'payer_fee', v_fee_payer, 'payer_food', v_food_payer,
                            'payer_returnable', v_ret_payer,
                            'rows_posted', v_rows, 'money_moved', v_moved);
end $$;

comment on function admin_change_outcome(uuid, text, text, text, text, text) is
  'Correct one part''s refusal: the reason and the payers change in place, and the money posted is the delta per cost line and account, so no cost line ever has two live versions. The delivery fee, its commission and the rider''s trip are charged once per order (0213), so they are corrected only by the decision holding them; a second refused part of the same order corrects its own food and leaves those three where the forward path put them (0221). reverses_entry_id on a delta names the forward row it adjusts, not a full reversal. A correction that moves no money posts no row.';

revoke execute on function admin_change_outcome(uuid, text, text, text, text, text)
  from public, anon;
grant execute on function admin_change_outcome(uuid, text, text, text, text, text)
  to authenticated;
