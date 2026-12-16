-- 0214: the one outcome function every actor calls.
--
-- The codes and the payer map are 0212, the money hook it fires is 0213. This
-- is the door: rider, admin, vendor or system calls it, the part's own state
-- machine and the reason's actor list decide what is legal, and the decision
-- row it writes is the fire-once record.

-- The one door. Every actor calls this; the part's state machine and the
-- reason's actor list decide what is legal, and the money hook has already run
-- by the time the status event lands.
create or replace function order_part_outcome(
  p_part_id uuid,
  p_outcome text,
  p_reason_code text,
  p_note text default null
) returns jsonb
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := (select auth.uid());
  v_part order_parts%rowtype;
  v_order orders%rowtype;
  v_reason refusal_reasons%rowtype;
  v_role text;
  v_note text := nullif(btrim(coalesce(p_note, '')), '');
  v_fee bigint := 0;
  v_food bigint := 0;
  v_ret bigint := 0;
  v_payer_fee text;
  v_payer_food text;
  v_payer_ret text;
  v_id uuid;
begin
  if v_uid is null then
    raise exception using errcode = 'P0001', message = 'outcome:not_signed_in';
  end if;
  if p_outcome is null or p_outcome not in ('refused', 'theft') then
    raise exception using errcode = 'P0001', message = 'outcome:invalid_outcome';
  end if;
  if v_note is not null and length(v_note) > 200 then
    raise exception using errcode = 'P0001', message = 'outcome:note_too_long';
  end if;
  select * into v_reason from refusal_reasons where code = p_reason_code;
  if not found then
    raise exception using errcode = 'P0001', message = 'outcome:unknown_reason';
  end if;

  -- lock order then part, the order every order-level writer uses (0106): the
  -- reverse deadlocked against admin_cancel_order and cancel_order.
  select order_id into v_order.id from order_parts where id = p_part_id;
  if v_order.id is null then
    raise exception using errcode = 'P0001', message = 'outcome:part_not_found';
  end if;
  perform 1 from orders where id = v_order.id for update;
  select * into v_part from order_parts where id = p_part_id for update;
  select * into v_order from orders where id = v_part.order_id;

  -- One ownership check for all four actors: apply_order_event checks the role
  -- against the step but never checks whose part it is (0026:57-77), so this is
  -- the only place ownership is decided for a refusal.
  if is_admin() then
    v_role := 'admin';
  elsif v_part.rider_id = v_uid then
    v_role := 'rider';
    if not exists (select 1 from user_roles ur where ur.user_id = v_uid
                    and ur.role = 'rider' and ur.status = 'approved') then
      raise exception using errcode = 'P0001', message = 'outcome:not_a_rider';
    end if;
  elsif is_vendor_member(v_part.vendor_id) then
    v_role := 'vendor';
  else
    raise exception using errcode = 'P0001', message = 'outcome:not_your_order';
  end if;
  if v_part.is_held then
    raise exception using errcode = 'P0001', message = 'outcome:part_held';
  end if;
  if not (v_role = any (v_reason.actors)) then
    raise exception using errcode = 'P0001', message = 'outcome:reason_not_allowed';
  end if;
  -- a second actor is told, never allowed to overwrite the first decision
  if exists (select 1 from part_outcomes where part_id = p_part_id
              and superseded_by is null) then
    raise exception using errcode = 'P0001', message = 'outcome:already_recorded';
  end if;

  if p_outcome = 'refused' then
    -- the rider is at the door with the food: picked up or on the way, and for
    -- a pickup part the counter, where the customer came and refused it.
    if not (case when v_part.fulfilment = 'pickup'
                 then v_part.status_code = 'ready_for_pickup'
                 else v_part.status_code in ('picked_up', 'on_the_way') end) then
      raise exception using errcode = 'P0001', message = 'outcome:wrong_step';
    end if;
    v_fee := v_order.delivery_fee_total - coalesce(v_order.delivery_discount, 0);
    v_food := refusal_food_piasters(p_part_id, true);
    v_ret := refusal_food_piasters(p_part_id, false);
    v_payer_fee := coalesce(refusal_payer_for(p_reason_code, 'delivery_fee', 'any'),
                            'customer');
    v_payer_food := coalesce(
      refusal_payer_for(p_reason_code, 'food', 'non_returnable'), 'customer');
    v_payer_ret := refusal_payer_for(p_reason_code, 'food', 'returnable');
  else
    -- theft: money only, admin only, on a part that already ended normally and
    -- whose cash the rider is holding. No status event, because a terminal part
    -- cannot move (0026:71-76).
    if v_role <> 'admin' then
      raise exception using errcode = 'P0001', message = 'outcome:not_admin';
    end if;
    if v_reason.code <> 'theft' then
      raise exception using errcode = 'P0001', message = 'outcome:reason_not_allowed';
    end if;
    if not exists (select 1 from status_steps ss
                    where ss.flow_code = v_part.flow_code
                      and ss.code = v_part.status_code
                      and ss.is_terminal and ss.kind = 'normal') then
      raise exception using errcode = 'P0001', message = 'outcome:wrong_step';
    end if;
    if not exists (select 1 from ledger_entries le
                    where le.part_id = p_part_id
                      and le.entry_type = 'cash_collected') then
      raise exception using errcode = 'P0001', message = 'outcome:no_cash';
    end if;
    v_food := refusal_food_piasters(p_part_id, true);
    v_ret := refusal_food_piasters(p_part_id, false);
    v_payer_food := 'rider';
    v_payer_ret := 'rider';
  end if;

  -- the decision row. Its trigger writes the money, and it runs while the items
  -- are still standing, which is where the food owed is counted from.
  insert into part_outcomes
    (part_id, order_id, outcome, reason_code, actor_id, actor_role, from_status,
     fee_piasters, food_piasters, returnable_piasters,
     payer_fee, payer_food, payer_returnable)
  values
    (p_part_id, v_part.order_id, p_outcome, p_reason_code, v_uid, v_role,
     v_part.status_code, v_fee, v_food, v_ret, v_payer_fee, v_payer_food, v_payer_ret)
  returning id into v_id;

  if p_outcome = 'refused' then
    -- the customer-refusal counter 0016/0092 and admin_customers read. Theft is
    -- not a customer refusing, so it writes no row here and never flags anyone.
    insert into refusals (part_id, customer_id, reason_code, outcome_id)
    values (p_part_id, v_order.customer_id, p_reason_code, v_id);

    -- the status event: the board, the timeline and the customer push all read
    -- from here, and 'refused' is its own terminal step (0212)
    insert into order_events (order_id, part_id, status_code, actor_id, actor_role, meta)
    values (v_part.order_id, p_part_id, 'refused', v_uid, v_role,
            jsonb_build_object('source', 'order_part_outcome',
                               'reason', p_reason_code, 'outcome_id', v_id));

    -- LAST, always: the food the customer owes was counted above, and stamping
    -- the lines first would make it free, silently (0065:8-12)
    update order_items set cancelled_at = now()
     where part_id = p_part_id and cancelled_at is null;
  end if;

  insert into audit_log (actor_id, action, table_name, row_id, diff)
  values (v_uid, 'order_part_outcome', 'part_outcomes', v_id::text,
          jsonb_build_object('part_id', p_part_id, 'order_id', v_part.order_id,
                             'outcome', p_outcome, 'reason', p_reason_code,
                             'actor_role', v_role, 'from_status', v_part.status_code,
                             'note', v_note));

  return jsonb_build_object('outcome_id', v_id, 'part_id', p_part_id,
                            'outcome', p_outcome, 'reason', p_reason_code,
                            'status', case when p_outcome = 'refused' then 'refused'
                                           else v_part.status_code end,
                            'payer_fee', v_payer_fee, 'payer_food', v_payer_food,
                            'payer_returnable', v_payer_ret,
                            'fee_piasters', v_fee, 'food_piasters', v_food,
                            'returnable_piasters', v_ret);
end;
$$;

comment on function order_part_outcome(uuid, text, text, text) is
  'Record an order-part outcome: refused (state machine, money, customer push) or theft (money only, admin). One live outcome per part, so a second actor gets already_recorded. Reason codes and who may pick them are rows (0212).';

do $$
declare f text;
begin
  foreach f in array array['refusal_write_money(uuid)', 'part_outcomes_write_money()']
  loop
    execute format('revoke all on function %s from public', f);
    if exists (select 1 from pg_roles where rolname = 'authenticated') then
      execute format('revoke all on function %s from authenticated', f);
    end if;
    if exists (select 1 from pg_roles where rolname = 'anon') then
      execute format('revoke all on function %s from anon', f);
    end if;
  end loop;
  foreach f in array array['order_part_outcome(uuid, text, text, text)'] loop
    execute format('revoke all on function %s from public, anon', f);
    if exists (select 1 from pg_roles where rolname = 'authenticated') then
      execute format('grant execute on function %s to authenticated', f);
    end if;
  end loop;
end $$;
