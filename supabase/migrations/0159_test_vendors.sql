-- 0159: a test vendor never reaches a customer (Ali, 9 Dec 2026, Telegram
-- 84150019, point 4: hide test vendors like "Demo Kitchen (test)").
--
-- What was wrong. The demo seed makes "Demo Kitchen (test)" an active vendor
-- (tools/seed_demo_menus.sh), and catalog_vendor_cards (0034, last defined in
-- 0057) returns every active vendor, so a customer browsing the app finds a
-- test kitchen on the home list, on its own page and in dish search (0078).
-- There was no flag to mark a vendor as test data.
--
-- What this does. vendors.is_test marks a vendor as test or demo data, off by
-- default. The two functions a customer browses through skip a test vendor, so
-- it cannot be found from the app at all. Nothing else changes: the row, its
-- branch, its menu and its orders stay, because the order e2e walks a real
-- order through that vendor; the demo seed marks it, and the e2e clears the
-- mark for the length of its own walk and puts it back (tools/seed_order_e2e.sh
-- and tools/cleanup_order_e2e.sh).
--
-- The vendor dashboard is not affected: a vendor reads its own rows under RLS,
-- not through these two functions, and an admin still sees every vendor.

alter table vendors add column if not exists is_test boolean not null default false;
comment on column vendors.is_test is
  'Test or demo data. A customer never sees it: catalog_vendor_cards and search_dishes skip it. Set by the demo seed; the order e2e clears it for its own run and puts it back.';

-- catalog_vendor_cards, 0057's shape with the test filter on the vendor. Same
-- return type, so create or replace keeps the grants it already has.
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
   where v.status = 'active' and not v.is_test
   and (p_vendor_id is null or v.id = p_vendor_id)
   order by v.created_at, v.id
$$;

revoke execute on function catalog_vendor_cards(uuid) from public;
grant execute on function catalog_vendor_cards(uuid) to anon, authenticated;

-- search_dishes, 0078's shape with the test filter on the vendor: a dish from a
-- test vendor never comes back from a customer search either.
create or replace function search_dishes(
  p_query text,
  p_open_only boolean default false,
  p_limit int default 30
)
returns table (
  item_id uuid,
  variant_id uuid,
  vendor_id uuid,
  item_name jsonb,
  vendor_name jsonb,
  price bigint,
  is_open boolean
)
language sql stable security definer set search_path = public, pg_temp as $$
  with q as (
    select search_norm(trim(p_query)) as norm
  ),
  words as (
    select w from q, regexp_split_to_table(q.norm, '\s+') w where w <> ''
  ),
  cheapest as (
    -- one row per item: its cheapest variant that can be bought
    select distinct on (v.item_id) v.item_id, v.id as variant_id, v.price
      from item_variants v
     where v.is_available
     order by v.item_id, v.price, v.sort_order
  ),
  found as (
    select i.id as item_id, c.variant_id, i.vendor_id, i.name as item_name,
           vd.name as vendor_name, c.price,
           vendor_is_open(vd.id) as is_open,
           search_norm(coalesce(i.name ->> 'en', '') || ' ' || coalesce(i.name ->> 'ar', ''))
             as dish_text,
           search_norm(coalesce(vd.name ->> 'en', '') || ' ' || coalesce(vd.name ->> 'ar', '') || ' '
             || coalesce(cat.name ->> 'en', '') || ' ' || coalesce(cat.name ->> 'ar', ''))
             as other_text
      from items i
      join vendors vd on vd.id = i.vendor_id and vd.status = 'active'
       and not vd.is_test
      join cheapest c on c.item_id = i.id
      left join categories cat on cat.id = i.category_id
     where i.is_available and i.deleted_at is null
  )
  select f.item_id, f.variant_id, f.vendor_id, f.item_name, f.vendor_name, f.price, f.is_open
    from found f, q
   where length(q.norm) >= 2
     and (not p_open_only or f.is_open)
     and not exists (
       select 1 from words w
        where strpos(f.dish_text || ' ' || f.other_text, w.w) = 0)
   -- dishes whose own name starts with the typed text first, then other
   -- name matches, open vendors before closed ones, then cheaper first
   order by (f.dish_text like q.norm || '%') desc,
            (strpos(f.dish_text, q.norm) > 0) desc,
            f.is_open desc, f.price, f.item_id
   limit least(greatest(coalesce(p_limit, 30), 1), 50)
$$;

revoke execute on function search_dishes(text, boolean, int) from public;
grant execute on function search_dishes(text, boolean, int) to anon, authenticated;
