-- 0354: the slots a shop can actually take, so the picker cannot offer a refusal.
--
-- The cart's picker offered half-hour steps from its own constants: a floor of
-- 30 minutes, a ceiling of seven days, and no idea of the shop's hours. A
-- customer could step to Thursday 03:00, confirm, and meet
-- place_order:vendor_closed at the last tap. The list has to come from the
-- server, which is the only side that knows the hours, the settings and how
-- many orders a mom already has.
--
-- schedule_slots answers with the times place_order will take for this bag:
-- half hours from scheduled_min_lead_min ahead, today in Africa/Cairo and never
-- after midnight (0351's rules, asked rather than restated), every shop open at
-- that time, and no vendor past her slot or day capacity (0346).
--
-- Two things are shared with the capacity trigger (0356), which is why they are
-- functions here rather than inline:
--   * slot_bucket, because two orders at 19:07 and 19:22 are the same half hour
--     to a mom cooking one dinner service, and 0346 counted only an exact
--     timestamp match;
--   * order_part_takes_its_slot, because a part she rejected is not a part she
--     is cooking, and 0346 counted it as taken.

create or replace function slot_bucket(p_at timestamptz) returns timestamptz
language sql immutable as $$
  select date_trunc('hour', p_at)
         + case when extract(minute from p_at) >= 30 then interval '30 minutes'
                else interval '0 minutes' end
$$;
comment on function slot_bucket(timestamptz) is
  'The half hour a scheduled time falls in (0354): 19:07 and 19:22 are both 19:00.';

create or replace function order_part_takes_its_slot(p_flow_code text, p_status_code text)
returns boolean
language sql stable set search_path = public, pg_temp as $$
  select not exists (
    select 1 from status_steps s
     where s.flow_code = p_flow_code and s.code = p_status_code
       and s.kind in ('cancel', 'reject'))
$$;
comment on function order_part_takes_its_slot(text, text) is
  'False for a part that was cancelled or rejected (0354): a slot a mom could not cook is free again.';

create or replace function schedule_slots(p_vendor_ids uuid[])
returns table (slot timestamptz)
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := auth.uid();
  v_lead int := coalesce(setting_num('scheduled_min_lead_min'), 30)::int;
  v_today date := (now() at time zone 'Africa/Cairo')::date;
  v_first timestamptz;
  v_last timestamptz;
  v_at timestamptz;
  v_open boolean;
  v_free boolean;
begin
  if v_uid is null then
    raise exception using errcode = 'P0001', message = 'schedule_slots:not_signed_in';
  end if;
  -- an empty bag has no shop to be open, so it has no slots to offer
  if p_vendor_ids is null or coalesce(array_length(p_vendor_ids, 1), 0) = 0 then
    return;
  end if;

  -- the first half hour at or after the floor
  v_first := date_trunc('hour', now() + make_interval(mins => v_lead));
  while v_first < now() + make_interval(mins => v_lead) loop
    v_first := v_first + interval '30 minutes';
  end loop;
  -- and the last one today: Q32 stops at midnight, so 23:30 is the end of it
  v_last := ((v_today + 1)::timestamp at time zone 'Africa/Cairo') - interval '30 minutes';

  v_at := v_first;
  while v_at <= v_last loop
    -- every shop in the bag has to be open then, at that time and not at now
    v_open := not exists (
      select 1 from unnest(p_vendor_ids) as v(id)
       where not vendor_is_open(v.id, v_at));
    -- and no shop in it may be full for that half hour or that day
    v_free := not exists (
      select 1 from unnest(p_vendor_ids) as v(id)
        join vendors vd on vd.id = v.id
       where (vd.slot_capacity is not null and vd.slot_capacity <= (
                select count(*) from order_parts p
                  join orders o on o.id = p.order_id
                 where p.vendor_id = vd.id
                   and slot_bucket(o.scheduled_for) = slot_bucket(v_at)
                   and order_part_takes_its_slot(p.flow_code, p.status_code)))
          or (vd.day_capacity is not null and vd.day_capacity <= (
                select count(*) from order_parts p
                  join orders o on o.id = p.order_id
                 where p.vendor_id = vd.id
                   and (o.scheduled_for at time zone 'Africa/Cairo')::date = v_today
                   and order_part_takes_its_slot(p.flow_code, p.status_code))));
    if v_open and v_free then
      slot := v_at;
      return next;
    end if;
    v_at := v_at + interval '30 minutes';
  end loop;
end $$;
comment on function schedule_slots(uuid[]) is
  'The times place_order will take for this bag (0354): half hours from the floor, today only, every shop open, no shop full.';

revoke execute on function schedule_slots(uuid[]) from public;
do $g$ begin
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    grant execute on function schedule_slots(uuid[]) to authenticated;
  end if;
end $g$;
revoke execute on function slot_bucket(timestamptz) from public;
revoke execute on function order_part_takes_its_slot(text, text) from public;
