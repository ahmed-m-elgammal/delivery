-- 0176: the rider position nothing wrote.
--
-- docs/open-items.md item 7. rider_locations has had the table (0007), the RLS
-- policies (0017, tightened in 0023: the rider's own row, admins read) and a
-- setting naming the interval (0010, `rider_location_interval_s`) since the
-- first week, and nothing in the app, the functions or the workers ever wrote a
-- row. rider_pool (0109) sorts by distance to the nearest branch, nulls last,
-- so with no rows every distance is null, the list falls back to ready time and
-- every card shows no distance. This file is the writer.
--
-- rider_report_location(lat, lng, accuracy_m, fixed_at)
--   * one row per rider, updated in place (0007, docs/schema-v1.md): the insert
--     is an upsert on the primary key, so the table stays the size of the
--     roster and no history accumulates;
--   * the position is written for auth.uid(). There is no argument naming a
--     rider, so one rider cannot move another's pin;
--   * refused for an account without an approved rider role, and for an
--     approved rider with no riders row, because a position nothing reads is
--     not worth a row;
--   * written only while riders.is_online. Shifts are still not built (tasks.md
--     2.3 is unticked and the shifts table is empty), so online is the flag the
--     rider sets with set_rider_online (0090) and the flag dispatch already
--     selects on (0053). When shifts land the gate gains "and has an open
--     shift", in this function only;
--   * going offline writes nothing and leaves the last position in place: the
--     admin board wants the last place a rider was seen, and a rider who was
--     never online has no row at all;
--   * the interval comes from rider_location_interval_s and is clamped here to
--     the same 5..300 the admin screen and setting_rules (0049) enforce, so a
--     value written around the screen cannot make a phone send every second;
--   * an unset interval answers not_configured and writes nothing, which is the
--     state this file starts from and then ends: the value below is set here
--     (30 seconds, Ali's number). A writer that invented a default in code
--     would be a business value outside the settings (AGENTS.md rule 5), and a
--     value Ali can clear is a case the answer still has to cover;
--   * a fix whose accuracy is worse than rider_location_max_accuracy_m() is
--     dropped, not stored. A 2 km accuracy circle puts a rider on the wrong side
--     of the city and would sort the pool by noise;
--   * a fix older than three intervals is dropped as stale. The caller sends the
--     time the fix was taken, so a phone that was asleep, in a lift or on a dead
--     network cannot write a position it took an hour ago. A clock ahead of the
--     server is read as now;
--   * errors are P0001 in the 'rider_order:' family the other rider functions
--     use (0084, 0109), and only for the two things that are not about the data:
--     not_signed_in, not_a_rider, plus rider:no_rider_row from 0090. Everything
--     about the fix itself is an answer, not an exception: {stored, reason,
--     interval_s, max_accuracy_m}, reason being offline, not_configured,
--     bad_point, poor_accuracy or stale. A refusal code for those would light an
--     error banner on a screen where nothing is wrong: a rider who just tapped
--     Offline, a fix taken under a bridge;
--   * the caller learns the interval and the accuracy gate from the answer, so
--     the app sends at the setting's cadence without a second read and can skip
--     a bad fix without a round trip;
--   * nothing here is on the claim path: rider_claim (0109) never reads
--     rider_locations and takes no lock this function could contend with. The
--     write is one row, upserted;
--   * no realtime, no history, no customer ever reads it (docs/schema-v1.md).

-- The interval, set here because nothing else could: the key was seeded empty in
-- 0010 ("set after the map test") and a writer that invented a default in code
-- would be a business value outside the settings (AGENTS.md rule 5). Ali
-- delegated the number on 15 Dec 2026: 30 seconds, which keeps "nearest first"
-- honest (a rider moves a street's width in 30 seconds, not a neighbourhood's)
-- and still leaves a phone able to last a shift with the app open. It stays a
-- setting, so he can change it on the Settings screen with no release; the
-- function below holds whatever it says to 5..300 either way.
--
-- Guarded on an empty value: re-applying this file, or a value Ali has since
-- changed, is left alone.
update settings
   set value = '30'::jsonb,
       description = 'Seconds between rider position updates (Ali, 15 Dec 2026)'
 where key = 'rider_location_interval_s'
   and value is null;

-- The accuracy a fix must beat to be stored, in metres. A technical guard, not a
-- business value: it measures GPS noise, and the pool's distance is only as good
-- as the circle the fix arrived in. A phone in a dense street reports 20 to 60 m;
-- a fix over 200 m is a cell-tower guess. One function so the check and the
-- answer the caller reads cannot disagree. If Ali wants it tunable it becomes a
-- setting (a row in 0010's seed, a row in 0049's rules, and the screen).
create or replace function rider_location_max_accuracy_m() returns numeric
language sql immutable as $$ select 200::numeric $$;

-- The one shape rider_report_location answers with.
create or replace function rider_location_answer(p_stored boolean, p_reason text,
                                                 p_interval_s int) returns jsonb
language sql immutable as $$
  select jsonb_build_object(
    'stored', p_stored,
    'reason', p_reason,
    'interval_s', p_interval_s,
    'max_accuracy_m', rider_location_max_accuracy_m())
$$;

create or replace function rider_report_location(
  p_lat double precision,
  p_lng double precision,
  p_accuracy_m numeric default null,
  p_fixed_at timestamptz default now()
) returns jsonb
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := (select auth.uid());
  v_interval numeric;
  v_interval_s int;
  v_online boolean;
  -- a fix from the future is a clock problem, not a position: read it as now
  v_fixed timestamptz := least(coalesce(p_fixed_at, now()), now());
begin
  if v_uid is null then
    raise exception using errcode = 'P0001', message = 'rider_order:not_signed_in';
  end if;
  if not has_role('rider') then
    raise exception using errcode = 'P0001', message = 'rider_order:not_a_rider';
  end if;
  if not exists (select 1 from riders r where r.user_id = v_uid) then
    raise exception using errcode = 'P0001', message = 'rider:no_rider_row';
  end if;

  -- the setting, held to the bounds 0049 already enforces on the screen
  v_interval := setting_num('rider_location_interval_s');
  v_interval_s := case when v_interval is null then null
                       else greatest(5, least(300, round(v_interval)::int)) end;

  select r.is_online into v_online from riders r where r.user_id = v_uid;
  if not coalesce(v_online, false) then
    return rider_location_answer(false, 'offline', v_interval_s);
  end if;
  if v_interval_s is null then
    return rider_location_answer(false, 'not_configured', null);
  end if;

  -- a point the device made up. (0,0) is what a phone reports before it has a
  -- fix, and it is in the Gulf of Guinea.
  if p_lat is null or p_lng is null
     or p_lat < -90 or p_lat > 90 or p_lng < -180 or p_lng > 180
     or (p_lat = 0 and p_lng = 0) then
    return rider_location_answer(false, 'bad_point', v_interval_s);
  end if;
  if p_accuracy_m is not null and p_accuracy_m > rider_location_max_accuracy_m() then
    return rider_location_answer(false, 'poor_accuracy', v_interval_s);
  end if;
  if v_fixed < now() - make_interval(secs => v_interval_s * 3) then
    return rider_location_answer(false, 'stale', v_interval_s);
  end if;

  -- one row per rider, in place. updated_at is the 0007 trigger's, so the row
  -- always says when the server last heard from this rider.
  insert into rider_locations (rider_id, location, accuracy_m)
  values (v_uid, st_setsrid(st_makepoint(p_lng, p_lat), 4326)::geography, p_accuracy_m)
  on conflict (rider_id) do update
    set location = excluded.location,
        accuracy_m = excluded.accuracy_m;

  return rider_location_answer(true, null, v_interval_s);
end $$;

-- The policy the table has had since 0023 is for all: a client can upsert its own
-- row through PostgREST, at any accuracy, at any cadence, which is the hole this
-- function exists to close. The write now goes through the function (security
-- definer, so it needs no policy of its own) and the client keeps only the read
-- it already had, its own row and the admin's for the board. Same shape the shift
-- work chose for shifts: a select-only policy, writes through a function that
-- checks. rider_locations_admin_read (0023) is untouched.
drop policy rider_locations_self on rider_locations;
create policy rider_locations_self on rider_locations for select
  using (rider_id = (select auth.uid()) and has_role('rider'));

revoke execute on function rider_report_location(double precision, double precision, numeric, timestamptz)
  from public, anon;
grant execute on function rider_report_location(double precision, double precision, numeric, timestamptz)
  to authenticated;
