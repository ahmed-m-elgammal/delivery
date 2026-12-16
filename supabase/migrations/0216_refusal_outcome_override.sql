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
  v_part order_parts%rowtype;
  v_reason refusal_reasons%rowtype;
  v_order_id uuid;
  v_fee_payer text;
  v_food_payer text;
  v_ret_payer text;
  v_note text := nullif(btrim(coalesce(p_note, '')), '');
  v_reversed int := 0;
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
  select * into v_part from order_parts where id = p_part_id for update;

  select * into v_old from part_outcomes where part_id = p_part_id;
  if not found then
    raise exception using errcode = 'P0001', message = 'outcome:not_recorded';
  end if;
  if v_old.outcome <> 'refused' then
    raise exception using errcode = 'P0001', message = 'outcome:not_changeable';
  end if;

  -- a null payer re-decides from the map for the new reason
  v_fee_payer := coalesce(p_payer_fee,
    refusal_payer_for(p_reason_code, 'delivery_fee', 'any'), 'customer');
  v_food_payer := coalesce(p_payer_food,
    refusal_payer_for(p_reason_code, 'food', 'non_returnable'), 'customer');
  v_ret_payer := coalesce(p_payer_returnable,
    refusal_payer_for(p_reason_code, 'food', 'returnable'));

  -- 1. undo the decision's money, one reversing row per row it wrote
  insert into ledger_entries
    (account_type, account_id, order_id, part_id, entry_type, amount,
     reverses_entry_id, note, outcome_id, created_by)
  select le.account_type, le.account_id, le.order_id, le.part_id, le.entry_type,
         -le.amount, le.id, 'outcome changed by an admin', v_old.id, v_uid
    from ledger_entries le
   where le.outcome_id = v_old.id
     and le.reverses_entry_id is null;
  get diagnostics v_reversed = row_count;

  -- 2. the decision, corrected in place. The corrected set is written by
  -- refusal_write_money under the same outcome_id, which 0213's net marker
  -- allows because the old set no longer stands.
  update part_outcomes
     set reason_code = p_reason_code, actor_id = v_uid, actor_role = 'admin',
         payer_fee = v_fee_payer, payer_food = v_food_payer,
         payer_returnable = v_ret_payer
   where id = v_old.id;
  perform refusal_write_money(v_old.id);

  -- 3. the refusal counter says the same thing as the decision it points at
  update refusals set reason_code = p_reason_code where outcome_id = v_old.id;

  insert into audit_log (actor_id, action, table_name, row_id, diff)
  values (v_uid, 'admin_change_outcome', 'part_outcomes', v_old.id::text,
          jsonb_build_object('part_id', p_part_id, 'order_id', v_old.order_id,
                             'reversed_rows', v_reversed,
                             'old_reason', v_old.reason_code,
                             'new_reason', p_reason_code,
                             'old_payers', jsonb_build_array(v_old.payer_fee,
                               v_old.payer_food, v_old.payer_returnable),
                             'new_payers', jsonb_build_array(v_fee_payer,
                               v_food_payer, v_ret_payer),
                             'note', v_note));

  return jsonb_build_object('outcome_id', v_old.id, 'part_id', p_part_id,
                            'reason', p_reason_code,
                            'payer_fee', v_fee_payer, 'payer_food', v_food_payer,
                            'payer_returnable', v_ret_payer,
                            'reversed_rows', v_reversed);
end $$;

comment on function admin_change_outcome(uuid, text, text, text, text, text) is
  'Change the reason and the payers on one part''s refusal: reverse the decision''s ledger rows, correct the decision in place, write the corrected money under the same outcome_id. Amounts are carried, never recomputed. Theft is not changeable here (0214 records it).';

revoke execute on function admin_change_outcome(uuid, text, text, text, text, text)
  from public, anon;
grant execute on function admin_change_outcome(uuid, text, text, text, text, text)
  to authenticated;
