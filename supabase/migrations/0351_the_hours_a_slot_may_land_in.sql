-- 0351: the hours a slot may land in, in one place.
--
-- Ali's decision, 26 Dec 2026: an order for later today, at least
-- scheduled_min_lead_min ahead (30, his number), on the same day in Africa/Cairo
-- and never after midnight (rules-v1 section 8, Q30 and Q32).
--
-- One function, because two callers ask the same question: place_order refuses
-- a slot that is not one of these (0352), and schedule_slots offers only these
-- (0357), so the picker cannot step somewhere the order will be refused.
--
-- The hours of the shop are the third part of the rule and they are not here:
-- they are per vendor and need the bag, so place_order asks vendor_is_open at
-- the slot and schedule_slots asks it for each step.

create or replace function place_order_slot(p_scheduled_for timestamptz)
returns timestamptz
language plpgsql stable set search_path = public, pg_temp as $$
declare
  v_lead int := coalesce(setting_num('scheduled_min_lead_min'), 30)::int;
begin
  if p_scheduled_for is null then
    return null;  -- an order for now
  end if;
  if p_scheduled_for < now() + make_interval(mins => v_lead) then
    raise exception using errcode = 'P0001', message = 'place_order:slot_too_soon';
  end if;
  if (p_scheduled_for at time zone 'Africa/Cairo')::date
     <> (now() at time zone 'Africa/Cairo')::date then
    raise exception using errcode = 'P0001', message = 'place_order:slot_too_far';
  end if;
  return p_scheduled_for;
end $$;
comment on function place_order_slot(timestamptz) is
  'The floor and the same-day ceiling a scheduled slot must clear (0351): scheduled_min_lead_min ahead, today in Cairo, nothing after midnight.';

revoke execute on function place_order_slot(timestamptz) from public;
do $g$ begin
  if exists (select 1 from pg_roles where rolname = 'anon') then
    revoke execute on function place_order_slot(timestamptz) from anon;
  end if;
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    revoke execute on function place_order_slot(timestamptz) from authenticated;
  end if;
end $g$;
