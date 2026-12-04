-- 0060: a delivered platform part writes its ledger entries.
--
-- record_delivery_ledger (0015, 0020, 0024, 0028) knows how to write the cash
-- the rider owes, the food the vendor is owed and Marketak's commission, but
-- nothing called it, so a delivered order left every balance at zero. The part
-- status only ever changes through an order_events row (0026 validates the
-- step and the role), so the ledger is written from there: right after the
-- event is applied, when the event puts a platform-rider delivery part into a
-- final, normal step (delivered).
--
-- The function is idempotent per part, so the same part can never be written
-- twice, and the whole-order delivery fee still rides with the first delivered
-- part that has a rider (rules-v1 Q5). The ledger is written in the same
-- transaction as the event: if it fails, the delivery does not happen.
--
-- Not covered, on purpose:
--   own-rider parts and pickup parts write no ledger entry [AGREED, rules-v1 9, 0045, 0058]
--   a platform part that reaches delivered with no rider: it is skipped here.
--     The admin screens always assign a rider first (admin_assign_rider).
--   refusals (record_refusal_ledger) stay a follow-up.
--
-- Trigger order: AFTER triggers fire by name, and order_events_apply (0016)
-- must run first so the part already shows the new status.

create or replace function order_events_write_ledger() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  v_part order_parts%rowtype;
begin
  if new.part_id is null then
    return new;
  end if;
  select * into v_part from order_parts where id = new.part_id;
  if not found
     or v_part.fulfilment is distinct from 'delivery'
     or v_part.delivery_mode is distinct from 'platform_riders'
     or v_part.rider_id is null then
    return new;
  end if;
  if exists (select 1 from status_steps ss
              where ss.flow_code = v_part.flow_code and ss.code = new.status_code
                and ss.is_terminal and ss.kind = 'normal') then
    perform record_delivery_ledger(new.order_id, new.actor_id);
  end if;
  return new;
end;
$$;

do $$
begin
  revoke all on function order_events_write_ledger() from public;
  if exists (select 1 from pg_roles where rolname = 'anon') then
    revoke all on function order_events_write_ledger() from anon;
  end if;
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    revoke all on function order_events_write_ledger() from authenticated;
  end if;
end $$;

drop trigger if exists order_events_ledger on order_events;
create trigger order_events_ledger
  after insert on order_events
  for each row execute function order_events_write_ledger();

-- Orders delivered before this trigger existed have no entries. Write them
-- once; the function skips every part that already has its food entry.
do $$
declare
  v_order uuid;
begin
  for v_order in
    select distinct p.order_id
      from order_parts p
      join status_steps ss on ss.flow_code = p.flow_code and ss.code = p.status_code
     where p.fulfilment = 'delivery' and p.delivery_mode = 'platform_riders'
       and p.rider_id is not null and ss.is_terminal and ss.kind = 'normal'
       and not exists (select 1 from ledger_entries le
                        where le.part_id = p.id and le.entry_type = 'vendor_food_due')
  loop
    perform record_delivery_ledger(v_order);
  end loop;
end $$;
