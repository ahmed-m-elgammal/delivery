-- 0057: busy mode that survives a reload, and one place_order that refuses a
-- busy vendor.
--
-- What was wrong. vendors.is_busy has existed since 0003 and the customer
-- cards have read it since 0034, but nothing ever wrote it: the dashboard's
-- pause was React state in one tab (BranchStatusProvider), so a reload put the
-- vendor back to taking orders, another device never saw the pause at all,
-- and place_order only ever checked vendor_is_open. A vendor could not
-- actually stop orders during a rush.
--
-- What this does. vendor_set_busy writes the switch. The pause carries an end
-- time (vendors.busy_until) as well as the flag, because a bare boolean plus a
-- browser timer leaves a vendor stuck busy for the rest of the day after a
-- closed laptop or a dead battery; with an end time the pause ends by itself.
-- vendor_is_busy() is the one definition of "busy right now": is_busy with no
-- end time means paused until someone resumes, is_busy with a past end time
-- means not busy any more. Every reader uses it, so a stale flag can never
-- show a busy vendor that is taking orders again.
--
-- The refusal. order_parts_busy_guard raises place_order:vendor_busy when a
-- part is inserted for a busy vendor. A trigger rather than another copy of
-- place_order: the function is 300 lines and has already been redefined once
-- (0035 to 0045), and a second copy is a second definition of every guard in
-- it. Every path that creates a part passes through here.
--
-- Busy is not closed (Ali 52401086, 0034): a busy vendor still shows as open,
-- and the dashboard says "new orders paused" rather than "closed". Pickup
-- parts are refused too: a pause stops every new order at that vendor.

alter table vendors add column if not exists busy_until timestamptz;
comment on column vendors.busy_until is
  'When the current pause ends. Null with is_busy true means paused until resumed. Read through vendor_is_busy(), never directly: is_busy stays true after the end time passes.';

-- the one definition of "busy right now"; internal, like vendor_is_open
create or replace function vendor_is_busy(p_vendor_id uuid, p_at timestamptz default now())
returns boolean
language sql stable security definer set search_path = public, pg_temp as $$
  select coalesce((
    select v.is_busy and (v.busy_until is null or v.busy_until > p_at)
      from vendors v
     where v.id = p_vendor_id), false)
$$;
-- Not callable by a client: it answers for any vendor id, and a client must
-- only ever ask about its own vendor (vendor_busy below does that check).
revoke execute on function vendor_is_busy(uuid, timestamptz) from public;

-- what the dashboard reads when it opens: the pause as the server sees it
create or replace function vendor_busy(p_vendor_id uuid) returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_busy boolean;
  v_until timestamptz;
begin
  if (select auth.uid()) is null then
    raise exception 'vendor_order:not_signed_in' using errcode = 'P0001';
  end if;
  if p_vendor_id is null or not is_vendor_member(p_vendor_id) then
    raise exception 'vendor_order:not_your_order' using errcode = 'P0001';
  end if;
  select vendor_is_busy(p_vendor_id), v.busy_until into v_busy, v_until
    from vendors v where v.id = p_vendor_id;
  return jsonb_build_object(
    'is_busy', coalesce(v_busy, false),
    -- the end time only matters while the pause is running
    'busy_until', case when coalesce(v_busy, false) then v_until end,
    'server_time', now());
end;
$$;

-- the pause switch: p_busy false resumes, p_minutes null pauses until resumed
create or replace function vendor_set_busy(
  p_vendor_id uuid, p_busy boolean, p_minutes int default null)
returns jsonb
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_until timestamptz;
begin
  if (select auth.uid()) is null then
    raise exception 'vendor_order:not_signed_in' using errcode = 'P0001';
  end if;
  if p_vendor_id is null or not is_vendor_member(p_vendor_id) then
    raise exception 'vendor_order:not_your_order' using errcode = 'P0001';
  end if;
  -- a pause is minutes, not a date: 24 hours is the technical ceiling
  if p_busy and p_minutes is not null and (p_minutes < 1 or p_minutes > 1440) then
    raise exception 'vendor_order:invalid_pause' using errcode = 'P0001';
  end if;
  if p_busy then
    v_until := case when p_minutes is null then null
                    else now() + make_interval(mins => p_minutes) end;
  end if;
  update vendors set is_busy = p_busy, busy_until = v_until where id = p_vendor_id;
  return jsonb_build_object('is_busy', p_busy, 'busy_until', v_until,
                            'server_time', now());
end;
$$;

-- a new part for a busy vendor is refused with the code the app already maps
create or replace function order_parts_busy_guard() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if vendor_is_busy(new.vendor_id) then
    raise exception using errcode = 'P0001', message = 'place_order:vendor_busy';
  end if;
  return new;
end;
$$;
drop trigger if exists order_parts_busy_guard on order_parts;
create trigger order_parts_busy_guard
  before insert on order_parts
  for each row execute function order_parts_busy_guard();

-- This is 0046's 19-column shape (pickup branch) with the busy change on top,
-- because 0046 merges first. Drop first: the live database's copy of this function can carry a different
-- column list than 0034, and create or replace cannot change a return type
drop function if exists catalog_vendor_cards(uuid);
create function catalog_vendor_cards(p_vendor_id uuid default null)
returns table (
  vendor_id uuid,
  type_code text,
  name jsonb,
  description jsonb,
  logo_key text,
  delivery_mode text,
  is_busy boolean,
  is_open boolean,
  next_open_at timestamptz,
  next_open_local timestamp,
  prep_time_min int,
  from_fee bigint,
  recent_orders bigint,
  is_new boolean,
  category_names jsonb,
  branch_id uuid,
  branch_name text,
  branch_address text,
  branch_phones text[]
)
language sql stable security definer set search_path = public, pg_temp as $$
  with clock as (
    select now() as ts,
           (now() at time zone 'Africa/Cairo') as local_ts
  ),
  hours as (
    -- every active branch's rows as concrete [start, end) instants, for the
    -- day before today up to a week ahead, in Cairo time
    select b.vendor_id, b.id as branch_id,
           ((d.day + h.opens) at time zone 'Africa/Cairo') as starts_at,
           ((d.day + h.closes
              + case when h.closes <= h.opens then interval '1 day' else interval '0' end)
             at time zone 'Africa/Cairo') as ends_at
      from vendor_branches b
      join branch_hours h on h.branch_id = b.id
      cross join clock c
      cross join lateral (
        select (date_trunc('day', c.local_ts) + (n || ' day')::interval) as day
          from generate_series(-1, 7) n) d
     where b.is_active
       and extract(dow from d.day)::int = h.weekday
  ),
  -- next opening: the first moment after now inside an hours window and
  -- outside every closure. A window that starts (or is running) under a
  -- closure opens when that closure ends, if the window is still running.
  -- Null for a vendor that is open now.
  next_open as (
    select w.vendor_id, min(w.eff) as at
      from (
        select h.vendor_id, h.ends_at,
               coalesce((select max(x.ends_at) from branch_closures x
                          where x.branch_id = h.branch_id
                            and x.starts_at <= greatest(h.starts_at, c.ts)
                            and greatest(h.starts_at, c.ts) < x.ends_at),
                        greatest(h.starts_at, c.ts)) as eff
          from hours h cross join clock c
         where h.ends_at > c.ts
      ) w cross join clock c
     where w.eff > c.ts and w.eff < w.ends_at
     group by w.vendor_id
  ),
  prep as (
    select vendor_id, min(prep_time_min) as minutes
      from vendor_branches where is_active group by vendor_id
  ),
  popular as (
    -- real orders only: parts whose current step is not a cancel or reject
    -- step in the status config (status is data, AGENTS.md rule 6)
    select p.vendor_id, count(*) as n
      from order_parts p
      join status_steps st on st.flow_code = p.flow_code and st.code = p.status_code
      cross join clock c
     where st.kind = 'normal' and p.created_at >= c.ts
           - make_interval(days => coalesce(setting_num('popular_window_days'), 30)::int)
     group by p.vendor_id
  )
  select v.id, v.type_code, v.name, v.description, v.logo_key,
         v.delivery_mode, vendor_is_busy(v.id, c.ts) as is_busy,
         oo.open_now as is_open,
         case when not oo.open_now then n.at end as next_open_at,
         -- the same instant as Cairo wall-clock time, so a phone in another
         -- time zone still shows the opening time the vendor means
         case when not oo.open_now then n.at at time zone 'Africa/Cairo' end
           as next_open_local,
         pr.minutes as prep_time_min,
         setting_num('base_delivery_fee')::bigint as from_fee,
         coalesce(po.n, 0) as recent_orders,
         v.created_at >= c.ts
           - make_interval(days => coalesce(setting_num('new_vendor_days'), 14)::int) as is_new,
         -- the card's category line, so the app needs no second query
         (select coalesce(jsonb_agg(ct.name order by ct.sort_order, ct.id), '[]'::jsonb)
            from categories ct where ct.vendor_id = v.id and ct.is_active) as category_names,
         -- the branch a customer collects from (0046): the same one place_order
         -- picks (oldest active), so the card and the order cannot disagree
         br.id as branch_id,
         br.name as branch_name,
         br.address as branch_address,
         br.phones as branch_phones
    from vendors v
    left join lateral (
      select b.id, b.name, b.address, b.phones
        from vendor_branches b
       where b.vendor_id = v.id and b.is_active
       order by b.created_at, b.id limit 1) br on true
    cross join clock c
    cross join lateral (select vendor_is_open(v.id, c.ts) as open_now) oo
    left join next_open n on n.vendor_id = v.id
    left join prep pr on pr.vendor_id = v.id
    left join popular po on po.vendor_id = v.id
   where v.status = 'active' and (p_vendor_id is null or v.id = p_vendor_id)
   order by v.created_at, v.id
$$;

revoke execute on function vendor_busy(uuid) from public, anon;
revoke execute on function vendor_set_busy(uuid, boolean, int) from public, anon;
grant execute on function vendor_busy(uuid) to authenticated;
grant execute on function vendor_set_busy(uuid, boolean, int) to authenticated;

revoke execute on function catalog_vendor_cards(uuid) from public;
grant execute on function catalog_vendor_cards(uuid) to anon, authenticated;
