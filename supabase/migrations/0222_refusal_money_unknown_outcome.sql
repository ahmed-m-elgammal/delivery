-- 0222: the money hook names the outcome it knows, and raises on any other.
--
-- 0213's refusal_write_money decides "if v_o.outcome = 'refused' ... else
-- theft": every value that is not 'refused' falls into the theft branch, which
-- reverses the rider's cash_collected and debits the food against him. Today
-- part_outcomes' check constraint admits only the two values, so the branch is
-- unreachable - but the day a third outcome is added and only the constraint is
-- widened, the money path silently reverses a rider's cash for a decision that
-- is not theft, and nothing raises. Naming theft and raising otherwise costs one
-- line and makes the next outcome a loud failure instead of a wrong ledger.
--
-- The body is 0213's, with that one branch changed. Nothing else in the forward
-- writer moves, and the ACL is restated at the end because a replace keeps it.

create or replace function refusal_write_money(p_outcome_id uuid)
returns void
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_o part_outcomes%rowtype;
  v_rider uuid;
begin
  select * into v_o from part_outcomes where id = p_outcome_id;
  if not found then
    return;
  end if;

  if v_o.outcome = 'refused' then
    perform record_refusal_ledger(v_o.part_id, v_o.actor_id, v_o.payer_fee,
                                  v_o.payer_food, v_o.payer_returnable, v_o.id);
    return;
  elsif v_o.outcome <> 'theft' then
    -- an outcome nobody has taught this path about. Refuse the decision rather
    -- than take a branch that moves a rider's cash.
    raise exception using errcode = 'P0001', message = 'outcome:unknown_outcome';
  end if;

  -- theft: money only. The rider took the food, so the cash_collected row the
  -- delivery wrote is reversed - he never collected it - and the food is
  -- debited against him. The trip fee stays: he made the trip. Nothing is
  -- written on a status, because the part is already terminal.
  select rider_id into v_rider from order_parts where id = v_o.part_id;
  if v_rider is null then
    raise exception 'refusal_write_money: theft on part % with no rider', v_o.part_id;
  end if;
  insert into ledger_entries
    (account_type, account_id, order_id, part_id, entry_type, amount,
     reverses_entry_id, note, outcome_id, created_by)
  select 'rider', v_rider, le.order_id, le.part_id, le.entry_type, -le.amount,
         le.id, 'theft: the cash was never collected', v_o.id, v_o.actor_id
    from ledger_entries le
   where le.part_id = v_o.part_id
     and le.entry_type = 'cash_collected'
     and le.reverses_entry_id is null;
  insert into ledger_entries
    (account_type, account_id, order_id, part_id, entry_type, amount, note,
     outcome_id, created_by)
  values
    ('rider', v_rider, v_o.order_id, v_o.part_id, 'adjustment',
     v_o.food_piasters + v_o.returnable_piasters,
     'theft: the food the rider took', v_o.id, v_o.actor_id);
end;
$$;

comment on function refusal_write_money(uuid) is
  'The one place a decision turns into money: refused writes the refusal ledger, theft reverses the cash and debits the food, and any other outcome raises outcome:unknown_outcome instead of being read as theft (0222).';

revoke all on function refusal_write_money(uuid) from public;
do $$
begin
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    revoke all on function refusal_write_money(uuid) from authenticated;
  end if;
  if exists (select 1 from pg_roles where rolname = 'anon') then
    revoke all on function refusal_write_money(uuid) from anon;
  end if;
end $$;
