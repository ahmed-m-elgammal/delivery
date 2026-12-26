-- 0346: how many orders a mom takes in one slot, and in one day.
--
-- Ali's decision, 26 Dec 2026: both caps, per slot and per day. A home kitchen
-- is one person cooking; the number is hers, so it lives on her row rather than
-- in a global setting that would be wrong for the next mom.
--
--   vendors.slot_capacity int   -- orders per chosen slot; null means no cap
--   vendors.day_capacity  int   -- orders per Cairo day; null means no cap
--
-- The check is a trigger on order_parts, for the same reason 0344's is: every
-- writer ends up there, and place_order is a 340 line function that does not
-- need a fourth copy. It only fires for a scheduled order - an order for now
-- has no slot to count.
--
-- The race: two customers taking her last slot at the same moment. The count and
-- the insert are one transaction, so the trigger takes a transaction-scoped
-- advisory lock on (vendor, slot) first. The second placement waits, counts
-- again, and is refused if the slot is now full. Without the lock both would
-- count the same number and both would get in.
--
-- 5b only: no slot grid, no admin screen for the numbers. Null is "no cap", so
-- every existing vendor is untouched until someone sets one.

alter table vendors
  add column if not exists slot_capacity int;
alter table vendors
  add column if not exists day_capacity int;
comment on column vendors.slot_capacity is
  'Orders this vendor takes in one scheduled slot (0346). Null means no cap.';
comment on column vendors.day_capacity is
  'Orders this vendor takes in one Cairo day (0346). Null means no cap.';

alter table vendors drop constraint if exists vendors_slot_capacity_positive;
alter table vendors add constraint vendors_slot_capacity_positive
  check (slot_capacity is null or slot_capacity > 0);
alter table vendors drop constraint if exists vendors_day_capacity_positive;
alter table vendors add constraint vendors_day_capacity_positive
  check (day_capacity is null or day_capacity > 0);

create or replace function a_mom_takes_so_many_orders() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_slot timestamptz;
  v_slot_cap int;
  v_day_cap int;
  v_in_slot int;
  v_in_day int;
begin
  select o.scheduled_for into v_slot from orders o where o.id = new.order_id;
  if v_slot is null then
    return new;  -- an order for now: there is no slot to count
  end if;

  select v.slot_capacity, v.day_capacity into v_slot_cap, v_day_cap
    from vendors v where v.id = new.vendor_id;
  if v_slot_cap is null and v_day_cap is null then
    return new;
  end if;

  -- one placement at a time for this vendor and this slot
  perform pg_advisory_xact_lock(hashtext(new.vendor_id::text || '@' || v_slot::text));

  if v_slot_cap is not null then
    select count(*) into v_in_slot
      from order_parts p join orders o on o.id = p.order_id
     where p.vendor_id = new.vendor_id
       and o.scheduled_for = v_slot
       and p.status_code <> 'cancelled';
    if v_in_slot >= v_slot_cap then
      raise exception using errcode = 'P0001', message = 'place_order:slot_full';
    end if;
  end if;

  if v_day_cap is not null then
    select count(*) into v_in_day
      from order_parts p join orders o on o.id = p.order_id
     where p.vendor_id = new.vendor_id
       and (o.scheduled_for at time zone 'Africa/Cairo')::date
           = (v_slot at time zone 'Africa/Cairo')::date
       and p.status_code <> 'cancelled';
    if v_in_day >= v_day_cap then
      raise exception using errcode = 'P0001', message = 'place_order:day_full';
    end if;
  end if;

  return new;
end;
$$;
comment on function a_mom_takes_so_many_orders() is
  'Refuses a scheduled placement past the vendor''s slot or day capacity (0346), under a lock so two customers cannot both take the last one.';

drop trigger if exists order_parts_capacity on order_parts;
create trigger order_parts_capacity
  before insert on order_parts
  for each row execute function a_mom_takes_so_many_orders();

revoke execute on function a_mom_takes_so_many_orders() from public;
do $g$ begin
  if exists (select 1 from pg_roles where rolname = 'anon') then
    execute 'revoke execute on function a_mom_takes_so_many_orders() from anon';
  end if;
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    execute 'revoke execute on function a_mom_takes_so_many_orders() from authenticated';
  end if;
end $g$;
