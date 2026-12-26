-- 0358: her cap counts the orders she is cooking, in the half hour they are for.
--
-- 0346 held three lines it did not mean:
--
--   * it counted by exact timestamp (o.scheduled_for = v_slot), so the cap only
--     bound when the caller's value matched the picker's to the microsecond and
--     any other caller walked past it. The half hour is the unit now
--     (slot_bucket, 0354): 19:07 and 19:22 are one dinner service to a mom.
--   * it counted a part she had rejected as taken (status_code <> 'cancelled'),
--     so refusing an order she cannot cook still burned the slot. A part that is
--     cancelled or rejected is not in her kitchen (order_part_takes_its_slot).
--   * it locked vendor+slot while the day cap spans slots, so two orders in two
--     slots could both pass the day cap. The lock is vendor+day now: a superset
--     of the slot lock, so one mom's day is serialised and the day cap holds.
--
-- The trigger, its name and its timing are unchanged: it is still the one place
-- every writer ends up, and it still only fires for a scheduled order.

create or replace function a_mom_takes_so_many_orders() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_slot timestamptz;
  v_day date;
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

  v_day := (v_slot at time zone 'Africa/Cairo')::date;
  -- one placement at a time for this vendor on this day: the day cap spans
  -- slots, so a slot lock would let two different slots pass it together
  perform pg_advisory_xact_lock(hashtext(new.vendor_id::text || '@' || v_day::text));

  if v_slot_cap is not null then
    select count(*) into v_in_slot
      from order_parts p join orders o on o.id = p.order_id
     where p.vendor_id = new.vendor_id
       and slot_bucket(o.scheduled_for) = slot_bucket(v_slot)
       and order_part_takes_its_slot(p.flow_code, p.status_code);
    if v_in_slot >= v_slot_cap then
      raise exception using errcode = 'P0001', message = 'place_order:slot_full';
    end if;
  end if;

  if v_day_cap is not null then
    select count(*) into v_in_day
      from order_parts p join orders o on o.id = p.order_id
     where p.vendor_id = new.vendor_id
       and (o.scheduled_for at time zone 'Africa/Cairo')::date = v_day
       and order_part_takes_its_slot(p.flow_code, p.status_code);
    if v_in_day >= v_day_cap then
      raise exception using errcode = 'P0001', message = 'place_order:day_full';
    end if;
  end if;

  return new;
end;
$$;
comment on function a_mom_takes_so_many_orders() is
  'Refuses a scheduled placement past the vendor''s slot or day capacity (0358): the half hour is the unit, a rejected part does not count, and the lock covers the day the day cap spans.';

revoke execute on function a_mom_takes_so_many_orders() from public;
do $g$ begin
  if exists (select 1 from pg_roles where rolname = 'anon') then
    revoke execute on function a_mom_takes_so_many_orders() from anon;
  end if;
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    revoke execute on function a_mom_takes_so_many_orders() from authenticated;
  end if;
end $g$;
