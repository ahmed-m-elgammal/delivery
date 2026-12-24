-- 0240: a shop that is created, or switched live, always has opening hours.
--
-- Why: eleven live shops were missing from the customer app on 24 Dec. A shop
-- made in the admin console gets its branch from admin_create_vendor (0209),
-- which writes a name and nothing else, so the branch has no branch_hours rows.
-- vendor_is_open (0034) joins branch_hours, so a branch with no rows is closed
-- every minute of every day: the console says Live, the vendor page says
-- closed, and the customer never sees the shop at all. admin_set_vendor_status
-- (0209) already refuses to go live without staff and an active branch, but it
-- says nothing about hours, so the last gate before a shop is announced lets
-- this through.
--
-- The default week is seven days of 00:00 to 00:00, which is what every shop
-- seeded in this repo already carries (supabase/seed/production-vendor-seed.sql
-- and the four real_menu_*_part1 seeds) and what vendor_is_open reads as open
-- all day: closes at or before opens runs one full day. A shop is live and
-- orderable from the minute it is approved, and its own Hours page narrows the
-- week from there.
--
-- Hours a shop has already set are never touched. The helper writes only into a
-- branch that has no rows at all, so a branch with a week, a single day, or a
-- split shift keeps exactly what it has. That is also why the backfill below is
-- a no-op for every branch that already has hours.
--
-- A week with no rows stays allowed in set_branch_hours (0042): 035 pins that a
-- vendor who empties the week is closed, and the write path is not the place to
-- argue with it. What changes is that nothing the product creates leaves a
-- branch in that state by accident.

-- Seven always-open days for a branch that has none. Returns the rows written:
-- 7 when it seeded the branch, 0 when the branch already had hours.
create or replace function seed_branch_hours(p_branch_id uuid)
returns int
language plpgsql set search_path = public, pg_temp as $$
declare
  v_written int := 0;
begin
  if p_branch_id is null then
    return 0;
  end if;
  if exists (select 1 from branch_hours where branch_id = p_branch_id) then
    return 0;
  end if;
  insert into branch_hours (branch_id, weekday, opens, closes)
    select p_branch_id, w, time '00:00', time '00:00'
      from generate_series(0, 6) w
    -- two admins pressing Activate at the same moment both pass the empty check
    -- above; the primary key on (branch_id, weekday, opens) then turns the
    -- second week into a 23505 the console would show as a raw failure
    on conflict do nothing;
  get diagnostics v_written = row_count;
  return v_written;
end $$;

comment on function seed_branch_hours(uuid) is
  'The week a branch trades before its vendor writes one: seven always-open days, written only into a branch with no rows (0240).';

-- Internal: called by the admin functions below, never by a client.
revoke execute on function seed_branch_hours(uuid) from public, anon, authenticated;

-- The shops that are already live and invisible: every branch of a live shop
-- with no hours gets the default week. A branch that has hours is skipped by the
-- helper itself, so nothing a shop set is overwritten. A branch of a shop that is
-- not live is left alone - it is seeded when the shop is switched live - so this
-- touches exactly the branches whose emptiness a customer could be seeing.
--
-- The trail says which shops it changed. "Never set" cannot be told from
-- "emptied on purpose" after the fact, and a week written into an unknown number
-- of branches is a change Ali has to be able to read back, so each shop it fills
-- gets one row naming its slug and how many of its branches were given a week.
insert into audit_log (actor_id, action, table_name, row_id, diff)
select null,
       'migration_0240_seed_branch_hours',
       'vendors',
       s.vendor_id::text,
       jsonb_build_object(
         'slug', s.slug,
         'reason', format('the default week was written into %s branch(es) with no opening hours', s.branches))
  from (select b.vendor_id, v.slug, count(*) as branches
          from vendor_branches b
          join vendors v on v.id = b.vendor_id
         where v.status = 'active'
           and seed_branch_hours(b.id) = 7
         group by b.vendor_id, v.slug) s;

create or replace function admin_create_vendor(
  p_type_code text, p_slug text, p_name jsonb,
  p_delivery_mode text default 'platform_riders', p_branch_name text default 'main')
returns uuid
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_id uuid;
  v_branch uuid;
  v_uid uuid := auth.uid();
begin
  if not is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;
  if p_slug is null or p_slug !~ '^[a-z0-9][a-z0-9-]{1,62}$' then
    raise exception 'vendor:bad_slug' using errcode = 'P0001';
  end if;
  if p_name is null or coalesce(p_name->>'ar', '') = '' or coalesce(p_name->>'en', '') = '' then
    raise exception 'vendor:name_needs_ar_and_en' using errcode = 'P0001';
  end if;
  if exists (select 1 from vendors where slug = p_slug) then
    raise exception 'vendor:slug_taken' using errcode = 'P0001';
  end if;
  insert into vendors (type_code, slug, name, status, delivery_mode)
    values (p_type_code, p_slug, p_name, 'draft', p_delivery_mode)
    returning id into v_id;
  insert into vendor_branches (vendor_id, name)
    values (v_id, coalesce(nullif(p_branch_name, ''), 'main'))
    returning id into v_branch;
  -- the branch trades from the start instead of waiting for a week that a
  -- vendor may never write: a shop with no hours cannot be ordered from (0240)
  perform seed_branch_hours(v_branch);
  insert into audit_log (actor_id, action, table_name, row_id, diff)
  values (v_uid, 'admin_create_vendor', 'vendors', v_id::text,
          jsonb_build_object('slug', p_slug, 'type_code', p_type_code,
                             'delivery_mode', p_delivery_mode));
  return v_id;
end $$;

create or replace function admin_set_vendor_status(p_vendor_id uuid, p_status text)
returns void
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := auth.uid();
  v_old text;
begin
  if not is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;
  if p_status not in ('draft', 'active', 'suspended') then
    raise exception 'vendor:bad_status' using errcode = 'P0001';
  end if;
  -- a vendor goes live only with a login that can run it and an open branch
  if p_status = 'active' and not (
       exists (select 1 from vendor_staff where vendor_id = p_vendor_id)
       and exists (select 1 from vendor_branches where vendor_id = p_vendor_id and is_active)) then
    raise exception 'vendor:needs_staff_and_branch' using errcode = 'P0001';
  end if;
  select status into v_old from vendors where id = p_vendor_id;
  if not found then
    raise exception 'vendor:not_found' using errcode = 'P0001';
  end if;
  -- going live means the customer can find the shop, and a branch with no week
  -- is closed every minute, so an empty branch is given the default week here
  -- rather than being announced as open while it cannot take an order. A
  -- branch whose vendor already wrote hours is left exactly as it is.
  if p_status = 'active' then
    perform seed_branch_hours(b.id)
      from vendor_branches b
     where b.vendor_id = p_vendor_id and b.is_active;
  end if;
  update vendors set status = p_status where id = p_vendor_id;
  insert into audit_log (actor_id, action, table_name, row_id, diff)
  values (v_uid, 'admin_set_vendor_status', 'vendors', p_vendor_id::text,
          jsonb_build_object('old', v_old, 'new', p_status));
end $$;

comment on function admin_set_vendor_status(uuid, text) is
  'Approve, suspend or park a vendor. Writes an audit_log row, and gives an empty branch the default week before it goes live (0209, 0240).';
