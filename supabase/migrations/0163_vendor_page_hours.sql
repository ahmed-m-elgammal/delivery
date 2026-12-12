-- 0163: the vendor page shows the branch's opening hours.
--
-- The app had the Open/Closed pill and nothing else: `catalog_vendor_cards`
-- (0034) carries `is_open` and the next opening, but no week, so a customer
-- could not see when a closed vendor opens or when an open one shuts. The week
-- lives in `branch_hours` and the holidays in `branch_closures`.
--
-- Read through a function rather than the tables for two reasons, and neither
-- of them is privacy: 0017 already lets any client read `branch_hours` and
-- `branch_closures` directly (`using (true)`), so this function is not a
-- boundary and does not pretend to be one. First, the client must not decide
-- "open now" or "which day is today" - `vendor_is_open` (0034) and
-- Africa/Cairo are the one definition, and a phone that recomputed either would
-- drift the first time the two disagreed. Second, the page needs the week and
-- the running closure in one shape, with the branch named, and one read that
-- answers all of it keeps the screen honest.
--
-- What this returns is display data only, one row per active branch of an
-- active vendor: the week as Cairo wall-clock 'HH24:MI' strings, and the
-- closure covering now, if there is one, so the page can name the holiday
-- instead of only flipping the pill. Times are Cairo wall clock on purpose: a
-- customer in another zone sees the hours the vendor means, the same way
-- `next_open_local` works on the cards (0034:129-131).
--
-- Weekday numbering is 0 = Sunday, the contract 0034 and the dashboard write.
-- `closes` earlier than `opens` means the branch closes after midnight; the
-- app marks that, and the open/closed answer stays with `vendor_is_open`.

create or replace function vendor_page_hours(p_vendor_id uuid)
returns table (
  branch_id uuid,
  branch_name jsonb,
  hours jsonb,
  closure jsonb
)
language sql stable security definer set search_path = public, pg_temp as $$
  with clock as (
    select now() as ts
  ),
  branches as (
    select b.id, b.created_at,
           -- always a {ar, en} object: a branch that only ever had the plain
           -- text name used to come back as a JSON string, which the app reads
           -- as no name at all
           coalesce(
             b.name_i18n,
             case when b.name is null then '{}'::jsonb
                  else jsonb_build_object('ar', b.name, 'en', b.name) end
           ) as name
      from vendor_branches b
      join vendors v on v.id = b.vendor_id
     where b.vendor_id = p_vendor_id
       and b.is_active
       and v.status = 'active'
  ),
  week as (
    select h.branch_id,
           jsonb_agg(jsonb_build_object(
             'weekday', h.weekday,
             'opens', to_char(h.opens, 'HH24:MI'),
             'closes', to_char(h.closes, 'HH24:MI')
           ) order by h.weekday, h.opens) as hours
      from branch_hours h
     where h.branch_id in (select id from branches)
     group by h.branch_id
  ),
  -- the closure that covers this moment; when two overlap, the one that ends
  -- last is the one that decides when the branch opens again
  covering as (
    select distinct on (x.branch_id)
           x.branch_id,
           jsonb_build_object(
             'ends_local', x.ends_at at time zone 'Africa/Cairo',
             -- whole Cairo days from today, so the page can say "today",
             -- "tomorrow" or name the day without deciding it itself
             'ends_day_offset', (x.ends_at at time zone 'Africa/Cairo')::date
                                - (c.ts at time zone 'Africa/Cairo')::date,
             'reason', x.reason
           ) as closure
      from branch_closures x
      cross join clock c
     where x.branch_id in (select id from branches)
       and x.starts_at <= c.ts and c.ts < x.ends_at
     order by x.branch_id, x.ends_at desc
  )
  select b.id,
         b.name,
         coalesce(w.hours, '[]'::jsonb),
         cov.closure
    from branches b
    left join week w on w.branch_id = b.id
    left join covering cov on cov.branch_id = b.id
   order by b.created_at, b.id
$$;

-- the customer app reads this, signed in or not, the way it reads the cards
revoke execute on function vendor_page_hours(uuid) from public;
do $grants$ begin
  if exists (select 1 from pg_roles where rolname = 'anon') then
    grant execute on function vendor_page_hours(uuid) to anon;
  end if;
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    grant execute on function vendor_page_hours(uuid) to authenticated;
  end if;
end $grants$;
