-- 0064: a recorded refusal writes its ledger entries.
--
-- record_refusal_ledger (0015, 0020, 0024) knows how to charge a customer who
-- does not take the order: the delivery fee, the non-returnable food, the
-- platform's commission and the rider's earning, all per rules-v1 section 7.
-- Nothing called it, so a refusal left every balance at zero and the customer
-- debt never appeared on the money screens. The refusal itself is a row in
-- refusals (0006), so the ledger is written from there: right after the row is
-- recorded, in the same transaction, by the database rather than by the caller.
--
-- A refusal that cannot be charged raises and takes the refusal row with it:
-- a part already delivered in the ledger cannot be refused (0024 raises
-- 'part is already delivered in the ledger'), and recording it as refused
-- anyway would double-charge the order.
--
-- The function is idempotent per part, so a second row for the same part adds
-- nothing, and the fee, its commission and the rider earning are charged once
-- per order by whichever path ledgers first (Q5, L1, L2).
--
-- Not covered, on purpose:
--   pickup and own-rider parts write no ledger entry [AGREED, rules-v1 9, Q36]:
--     a pickup no-show still counts as a refusal for the flag, and still writes
--     nothing, because record_refusal_ledger returns early for those parts
--   settling or waiving the customer's debt is the money screens' job (0059)
--
-- Trigger order: AFTER triggers fire by name, and refusals_flag (0016) keeps
-- the rolling count; the two are independent, and either one raising rolls the
-- whole insert back.

create or replace function refusals_write_ledger() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  -- the customer is the party who refused, so the entries record them
  perform record_refusal_ledger(new.part_id, new.customer_id);
  return new;
end;
$$;

do $$
begin
  revoke all on function refusals_write_ledger() from public;
  if exists (select 1 from pg_roles where rolname = 'anon') then
    revoke all on function refusals_write_ledger() from anon;
  end if;
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    revoke all on function refusals_write_ledger() from authenticated;
  end if;
end $$;

drop trigger if exists refusals_ledger on refusals;
create trigger refusals_ledger
  after insert on refusals
  for each row execute function refusals_write_ledger();

-- Refusals recorded before this trigger existed have no entries. Write them
-- once: skip the parts that already carry refusal entries, the parts already
-- delivered in the ledger (the function would raise on them), and the parts
-- sitting in a delivered step. Pickup and own-rider parts are left alone; the
-- function skips them by itself.
do $$
declare
  v_ref refusals%rowtype;
begin
  for v_ref in
    select r.* from refusals r
      join order_parts p on p.id = r.part_id
     where not exists (select 1 from ledger_entries le
                        where le.part_id = r.part_id
                          and le.entry_type in ('refusal_food_due', 'rider_earning',
                                                'cash_collected', 'vendor_food_due'))
       and not exists (select 1 from status_steps ss
                        where ss.flow_code = p.flow_code and ss.code = p.status_code
                          and ss.is_terminal and ss.kind = 'normal')
     order by r.at, r.id
  loop
    perform record_refusal_ledger(v_ref.part_id, v_ref.customer_id);
  end loop;
end $$;
