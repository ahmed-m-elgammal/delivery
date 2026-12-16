-- 0216: an admin changes the outcome on one part, and the money follows it.
--
-- The decision a refusal records can be wrong: the reason was guessed at the
-- door, or an admin later finds the rider took the food. The ledger is
-- append-only (AGENTS.md), so the money is not edited: the decision's rows are
-- reversed with reverses_entry_id pointing at each one, and the corrected
-- decision writes its own set under the same outcome_id. 0213's marker asks
-- whether the money still stands, so the rewrite is not mistaken for a retry.
--
-- The decision row is updated in place rather than superseded by a second row.
-- A supersede shape cannot be written against 0212's unique index: the
-- replacement is live the moment it is inserted, so the index rejects it before
-- the old row's pointer can move, and moving the pointer first fails the
-- foreign key on a row that does not exist yet. One row per part, corrected,
-- with the audit row carrying what it was and what it became, is both the
-- smaller mechanism and the one that cannot be half-applied.
--
-- Amounts are carried from the decision, never recomputed: recording a refusal
-- stamps the part's lines cancelled, so the food can no longer be counted from
-- them. Only the reason and the three payers change, and a null payer means
-- "decide it again from the map", so a new reason re-decides the money without
-- the screen having to know the map.
--
-- Not allowed here: a theft outcome. Theft is money-only and has no status to
-- go back to; an admin who thinks a delivered part was stolen records theft
-- through order_part_outcome instead (0214).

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
  v_rows int := 0;
  v_moved jsonb;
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

  -- What the corrected decision should have charged, per account and cost line.
  -- Aggregated before the join, on purpose: the food arrives as two rows per
  -- account - the non-returnable amount and the returnable one - and joining
  -- those two to the single charged row fans out, so every food delta came out
  -- as target minus twice what was charged. One row per key, then the join.
  with target_raw(account_type, account_id, entry_type, amount) as (
    select * from (values
      ('customer', v_order.customer_id, 'refusal_fee',
       case when v_fee_payer = 'customer' then v_old.fee_piasters else 0 end),
      ('platform', platform_account_id(), 'platform_fee',
       case when v_fee_payer = 'customer' then v_commission else 0 end),
      ('rider', v_rider, 'adjustment',
       case when v_fee_payer = 'rider' then v_old.fee_piasters else 0 end),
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
       case when v_food_payer <> 'rider' and v_ret_payer is distinct from 'rider'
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

  -- the audit row answers "what did this correction cost us" on its own
  insert into audit_log (actor_id, action, table_name, row_id, diff)
  values (v_uid, 'admin_change_outcome', 'part_outcomes', v_old.id::text,
          jsonb_build_object('part_id', p_part_id, 'order_id', v_old.order_id,
                             'old_reason', v_old.reason_code,
                             'new_reason', p_reason_code,
                             'old_payers', jsonb_build_array(v_old.payer_fee,
                               v_old.payer_food, v_old.payer_returnable),
                             'new_payers', jsonb_build_array(v_fee_payer,
                               v_food_payer, v_ret_payer),
                             'money_moved', v_moved,
                             'note', v_note));

  return jsonb_build_object('outcome_id', v_old.id, 'part_id', p_part_id,
                            'reason', p_reason_code,
                            'payer_fee', v_fee_payer, 'payer_food', v_food_payer,
                            'payer_returnable', v_ret_payer,
                            'rows_posted', v_rows, 'money_moved', v_moved);
end $$;

comment on function admin_change_outcome(uuid, text, text, text, text, text) is
  'Correct one part''s refusal: the reason and the payers change in place, and the money posted is the delta per cost line and account, so no cost line ever has two live versions. reverses_entry_id on a delta names the forward row it adjusts, not a full reversal. A correction that moves no money posts no row.';

revoke execute on function admin_change_outcome(uuid, text, text, text, text, text)
  from public, anon;
grant execute on function admin_change_outcome(uuid, text, text, text, text, text)
  to authenticated;
