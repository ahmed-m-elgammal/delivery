-- The vendor map's data: one point per branch, and how far that point is from
-- the customer's own address.
--
-- The home list already carries what a pin's card says - open or closed now,
-- prep time, the delivery fee, the offer through its own repository - but not
-- where the branch is. catalog_vendor_cards gains lat, lon and distance_m and
-- two optional parameters for the customer's point, so the same call serves the
-- list (no point, no distance) and the map (a point, a distance per branch).
--
-- The signature changes, so the function is dropped and recreated and the
-- grants are reissued. The rows, their order and every existing column are
-- unchanged: a caller that passes only p_vendor_id gets exactly what it got
-- from 0189.

drop function if exists catalog_vendor_cards(uuid);

create function catalog_vendor_cards(
  p_vendor_id uuid default null,
  -- the customer's own point, for the distance each pin shows. Null means
  -- no distance, which is what the home list asks for.
  p_near_lat double precision default null,
  p_near_lon double precision default null
)
returns table (
  vendor_id uuid,
  type_code text,
  name jsonb,
  description jsonb,
  logo_key text,
  cover_key text,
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
  branch_phones text[],
  -- the branch's own point, and how far it is from p_near_*. Both are null
  -- when the branch has no location, and distance_m is null when no point
  -- was given: a map pin without a position is not a pin.
  lat double precision,
  lon double precision,
  distance_m double precision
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
  select v.id, v.type_code, v.name, v.description, v.logo_key, v.cover_key,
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
         br.phones as branch_phones,
         -- geography is lon/lat, so x is the longitude and y the latitude
         case when br.location is null then null
              else st_y(br.location::geometry) end as lat,
         case when br.location is null then null
              else st_x(br.location::geometry) end as lon,
         case when br.location is null
                   or p_near_lat is null or p_near_lon is null then null
              else st_distance(
                     br.location,
                     st_setsrid(st_makepoint(p_near_lon, p_near_lat), 4326)::geography)
         end as distance_m
    from vendors v
    left join lateral (
      select b.id, b.name, b.address, b.phones, b.location
        from vendor_branches b
       where b.vendor_id = v.id and b.is_active
       order by b.created_at, b.id limit 1) br on true
    cross join clock c
    cross join lateral (select vendor_is_open(v.id, c.ts) as open_now) oo
    left join next_open n on n.vendor_id = v.id
    left join prep pr on pr.vendor_id = v.id
    left join popular po on po.vendor_id = v.id
   where v.status = 'active' and not v.is_test
     and (p_vendor_id is null or v.id = p_vendor_id)
   order by v.created_at, v.id
$$;

revoke execute on function catalog_vendor_cards(uuid, double precision, double precision) from public;
grant execute on function catalog_vendor_cards(uuid, double precision, double precision) to anon, authenticated;
