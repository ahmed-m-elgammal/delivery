-- 0034: customer-facing vendor cards for the app home.
--
-- A customer cannot build a vendor card from table reads: the fee and speed
-- settings are not in public_settings_keys (0018), open or closed needs
-- branch_hours and closures in Cairo time, and "popular" needs order_parts
-- counts that RLS hides. This security definer function returns exactly the
-- card fields, for active vendors only. It exposes no setting by name, only
-- the single "from" delivery fee (rules-v1 Q-J: "from X" until an address is
-- known).
--
-- branch_hours.weekday is 0 to 6 with no start day in schema-v1. This uses
-- the Postgres convention, 0 = Sunday, judged in Africa/Cairo. A vendor
-- dashboard that writes 0 = Monday must change it here too.
-- A branch is open when now falls in a row for today, or in the past-midnight
-- tail of yesterday's row (closes earlier than opens), and no closure covers
-- now. A vendor is open when any active branch is open.

insert into settings (key, value, description) values
  ('new_vendor_days', '14', 'Days a vendor counts as new on the home screen');

create or replace function catalog_vendor_cards()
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
  prep_time_min int,
  from_fee bigint,
  recent_orders bigint,
  is_new boolean
)
language sql stable security definer set search_path = public as $$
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
  open_now as (
    select distinct h.vendor_id
      from hours h cross join clock c
     where h.starts_at <= c.ts and c.ts < h.ends_at
       and not exists (
         select 1 from branch_closures x
          where x.branch_id = h.branch_id
            and x.starts_at <= c.ts and c.ts < x.ends_at)
  ),
  next_open as (
    select h.vendor_id, min(h.starts_at) as at
      from hours h cross join clock c
     where h.starts_at > c.ts
     group by h.vendor_id
  ),
  prep as (
    select vendor_id, min(prep_time_min) as minutes
      from vendor_branches where is_active group by vendor_id
  ),
  popular as (
    select p.vendor_id, count(*) as n
      from order_parts p cross join clock c
     where p.created_at >= c.ts
           - make_interval(days => coalesce(setting_num('popular_window_days'), 30)::int)
     group by p.vendor_id
  )
  select v.id, v.type_code, v.name, v.description, v.logo_key,
         v.delivery_mode, v.is_busy,
         (o.vendor_id is not null) as is_open,
         n.at as next_open_at,
         pr.minutes as prep_time_min,
         setting_num('base_delivery_fee')::bigint as from_fee,
         coalesce(po.n, 0) as recent_orders,
         v.created_at >= c.ts
           - make_interval(days => coalesce(setting_num('new_vendor_days'), 14)::int) as is_new
    from vendors v
    cross join clock c
    left join open_now o on o.vendor_id = v.id
    left join next_open n on n.vendor_id = v.id
    left join prep pr on pr.vendor_id = v.id
    left join popular po on po.vendor_id = v.id
   where v.status = 'active'
   order by v.created_at, v.id
$$;

revoke execute on function catalog_vendor_cards() from public;
grant execute on function catalog_vendor_cards() to anon, authenticated;
