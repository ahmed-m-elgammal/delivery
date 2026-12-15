-- 0189: a vendor puts its own logo and cover on the customer app, from the
-- vendor dashboard.
--
-- What was missing. vendors.logo_key and vendors.cover_key have existed since
-- 0003 and nothing ever wrote them. catalog_vendor_cards has returned logo_key
-- since 0034 and no client read it, so the app drew its placeholder tile in all
-- three picture slots (home card, vendor info card, vendor page cover) and said
-- so in a comment: "logos stay placeholders until vendor upload exists".
--
-- Where a picture lives. The same gateway the menu photos already use
-- (workers/menu-photos) stores it in the same private R2 bucket under
-- brands/<vendor>/<uuid>.<ext> and serves it to anybody at
-- /brand/<vendor>/<file>, exactly as /menu/<vendor>/<file> serves a menu photo.
-- No new bucket, no new secret, and no new build value in the app: the photo
-- base address the release lanes already pass covers both routes.
--
-- Who may write the key. A function, not an update policy, for the reason 0051
-- gives: a policy limits which rows a caller may touch, not which columns, so a
-- vendor could rewrite status, type_code or commission_pct_override on its own
-- row. vendors has only a read policy (0017), so a direct update from the
-- dashboard changes nothing today. set_vendor_branding owns the write: it checks
-- the caller with is_vendor_member, and it accepts only a key the gateway could
-- have written for that same vendor, so one vendor can never point its logo at
-- another vendor's picture. p_key null or empty clears the slot, which is how a
-- vendor goes back to the placeholder.
--
-- Errors are P0001 with 'vendor_branding:<code>' so the dashboard maps a code to
-- a localized line and never shows server text:
--   not_signed_in, not_your_vendor, invalid_kind, invalid_key
--
-- catalog_vendor_cards gains cover_key (logo_key was already in it) so the app
-- reads both from the one call it already makes for the home list and for the
-- vendor page. Drop first: create or replace cannot change a return type, and
-- the live project's copy can carry a different column list than this repo's.

create or replace function set_vendor_branding(
  p_vendor_id uuid,
  p_kind text,
  p_key text
) returns text
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_key text;
begin
  if (select auth.uid()) is null then
    raise exception 'vendor_branding:not_signed_in' using errcode = 'P0001';
  end if;
  if p_vendor_id is null or not is_vendor_member(p_vendor_id) then
    raise exception 'vendor_branding:not_your_vendor' using errcode = 'P0001';
  end if;
  if p_kind is null or p_kind not in ('logo', 'cover') then
    raise exception 'vendor_branding:invalid_kind' using errcode = 'P0001';
  end if;

  v_key := nullif(btrim(coalesce(p_key, '')), '');
  -- the only shape the gateway writes: brands/<this vendor>/<uuid>.<ext>
  if v_key is not null and v_key !~ (
       '^brands/' || p_vendor_id::text
       || '/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.(jpg|png|webp)$')
  then
    raise exception 'vendor_branding:invalid_key' using errcode = 'P0001';
  end if;

  if p_kind = 'logo' then
    update vendors set logo_key = v_key where id = p_vendor_id;
  else
    update vendors set cover_key = v_key where id = p_vendor_id;
  end if;
  return v_key;
end $$;

revoke execute on function set_vendor_branding(uuid, text, text) from public;
grant execute on function set_vendor_branding(uuid, text, text) to authenticated;

-- 0057's 19-column shape with cover_key added beside logo_key.
drop function if exists catalog_vendor_cards(uuid);
create function catalog_vendor_cards(p_vendor_id uuid default null)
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
