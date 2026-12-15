-- 0175: a delivery address may be saved without a map point.
--
-- Ali's decision, 15 Dec 2026 (option 3 of the three put to him): a customer
-- who will not or cannot give a point may still save a typed address and order.
-- The address itself stays required; only the coordinates become optional, and
-- an address saved without them carries its own mark - the absent point - so
-- the rider's card can say there is no pin and to call on arrival.
--
-- What was wrong, and why this is a schema change rather than an app one. The
-- app could only reach a saved address two ways: "use my current location",
-- which returns nothing when the customer refuses the permission or the device
-- has location off, and the pin picker, which draws a map only when the build
-- carries MAP_TILES_URL (packages/location/lib/src/data/map_endpoints.dart:6,
-- and the release lanes allow it empty). With no tiles and no permission the
-- customer had no path at all: address_view_model.dart:145 returned from save()
-- with no fix, and behind it add_address refused null coordinates
-- (0156:158-162) and addresses_point_when_live refused the row (0173:35-37).
-- The app even offered the way out - pin_picker_screen.dart:202 "Type the
-- address instead" - and the form it returned to could not save. So the dead
-- end was reachable from the app's own words, and it is what the App Store
-- notes flagged as a risk (docs/app-store/review-notes.md, placeholders.md 24).
--
-- What this migration does not change, deliberately. A point that is given is
-- still checked exactly as before: an out-of-range pair, and the (0, 0) a
-- device reports with no fix, are refused with the same code. Half a point is
-- refused too, so "no point" has one spelling in the table and not two. The
-- line rule (0086) is untouched, and the guard the dropped constraint gave
-- comes back saying what was actually meant: a live address needs a line or a
-- point, never neither. The line is the column the rider reads; the point was
-- only ever the way the fee engine measured.
--
-- The fee. quote_cart and place_order read a distance only when a setting makes
-- it matter - per-distance mode, or a delivery_range_km (0166:187-192,
-- 0167:112-118) - and flat mode, the seeded default (0010:56), sends distance
-- 0 for every order whether or not the address has a point. So a point-less
-- address prices exactly like a pinned one in flat mode, and in per-distance
-- mode it is refused honestly with place_order:address_no_location
-- (0166:203) rather than priced off a point nobody gave. Q3 leaves
-- delivery_range_km unset, so nothing counts as out of range either way.

alter table addresses drop constraint if exists addresses_point_when_live;

-- The replacement guard, NOT VALID as in 0086 and 0156: it binds every new and
-- updated row without refusing this migration on rows that already exist. It
-- says the smallest true thing now that the point is optional: a live address
-- has to say where it is somehow, so it needs a line or a point, never neither.
-- A line without a point is the case this migration exists for; a point without
-- a line stays allowed, because erasing the line alone is what
-- delete_my_account (0173) and 0097's erasure path do, and 086 tests it.
alter table addresses
  add constraint addresses_line_when_live
  check (deleted_at is not null or line is not null or location is not null)
  not valid;

create or replace function add_address(
  p_line text,
  p_phone text,
  p_lat double precision,
  p_lon double precision,
  p_label text default null,
  p_make_default boolean default true,
  p_floor text default null,
  p_apartment text default null,
  p_landmark text default null,
  p_note text default null
) returns uuid
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := auth.uid();
  v_line text := btrim(coalesce(p_line, ''));
  v_phone text := btrim(coalesce(p_phone, ''));
  v_label text := nullif(btrim(coalesce(p_label, '')), '');
  -- the four parts of a door a street line cannot hold (0156). Empty and
  -- whitespace are stored as null, so "no landmark" has one spelling.
  v_floor text := nullif(btrim(coalesce(p_floor, '')), '');
  v_apartment text := nullif(btrim(coalesce(p_apartment, '')), '');
  v_landmark text := nullif(btrim(coalesce(p_landmark, '')), '');
  v_note text := nullif(btrim(coalesce(p_note, '')), '');
  v_has_any boolean;
  v_saved int;
  v_max int;
  v_default boolean;
  v_loc text;
  v_id uuid;
begin
  if v_uid is null then
    raise exception using errcode = 'P0001', message = 'add_address:not_signed_in';
  end if;
  -- a guest has no users row, and the address points at one
  if not exists (select 1 from users where id = v_uid and deleted_at is null) then
    raise exception using errcode = 'P0001', message = 'add_address:profile_incomplete';
  end if;

  -- a line has to be something a rider can act on, not just a non-empty
  -- string: at most 200 characters and at least one letter once trimmed. The
  -- same predicate as the addresses_line_is_an_address constraint, so the app
  -- gets its own code here instead of a raw check violation.
  if v_line = '' or length(v_line) > 200
     or regexp_replace(v_line,
          '[[:digit:][:punct:][:space:]٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹،؛؟٪٫٬۔«»]',
          '', 'g') = '' then
    raise exception using errcode = 'P0001', message = 'add_address:invalid_line';
  end if;
  -- digits only once spaces, dashes and a leading plus are gone, 7 to 15 of
  -- them: a phone a rider can actually dial, without pinning one country's
  -- format in the database
  if length(regexp_replace(v_phone, '[\s\-+]', '', 'g')) not between 7 and 15
     or regexp_replace(v_phone, '[\s\-+]', '', 'g') !~ '^[0-9]+$' then
    raise exception using errcode = 'P0001', message = 'add_address:invalid_phone';
  end if;
  if length(v_label) > 40 then
    raise exception using errcode = 'P0001', message = 'add_address:label_too_long';
  end if;
  -- the same caps as addresses_details_are_short: a floor and a flat are a
  -- number and a letter or two, a landmark is one sentence, a note is two
  if coalesce(length(v_floor), 0) > 20
     or coalesce(length(v_apartment), 0) > 20
     or coalesce(length(v_landmark), 0) > 120
     or coalesce(length(v_note), 0) > 200 then
    raise exception using errcode = 'P0001', message = 'add_address:details_too_long';
  end if;
  -- The point is optional (0175): a customer who will not give one still gets
  -- an address, and the absent point is what the rider's card reads as "no
  -- pin". Half a point never is - the app sends both numbers or neither - and
  -- a point that IS given is checked as it always was, so a real coordinate
  -- and not the (0, 0) a device reports with no fix yet.
  if (p_lat is null) <> (p_lon is null) then
    raise exception using errcode = 'P0001', message = 'add_address:invalid_location';
  end if;
  if p_lat is not null
     and (p_lat < -90 or p_lat > 90 or p_lon < -180 or p_lon > 180
          or (p_lat = 0 and p_lon = 0)) then
    raise exception using errcode = 'P0001', message = 'add_address:invalid_location';
  end if;

  -- one call per customer at a time: the lock is what keeps two saves from
  -- interleaving between the clear and the insert (the unique index is the
  -- backstop when they somehow still do)
  perform 1 from users where id = v_uid for update;

  -- a cap on saved addresses, read from settings, refused as a code
  select coalesce(setting_num('max_saved_addresses'), 10)::int into v_max;
  select count(*) into v_saved
    from addresses where user_id = v_uid and deleted_at is null;
  if v_saved >= v_max then
    raise exception using errcode = 'P0001', message = 'add_address:too_many';
  end if;

  -- the first address a customer saves is their default whatever the caller
  -- asked for: an address with no default leaves checkout with nowhere to go
  select exists (
    select 1 from addresses where user_id = v_uid and deleted_at is null
  ) into v_has_any;

  if p_make_default or not v_has_any then
    update addresses set is_default = false
     where user_id = v_uid and is_default and deleted_at is null;
    v_default := true;
  else
    v_default := false;
  end if;

  -- The point is written as a text literal and parsed by the column's own type
  -- in one statement, so the same function works where the location is a
  -- geography (production, PostGIS) and where the local test database has only
  -- a plain point type. No point means a null column, never a placeholder.
  v_loc := case
    when p_lat is null then null
    when exists (select 1 from pg_extension where extname = 'postgis')
      then format('SRID=4326;POINT(%s %s)', p_lon, p_lat)
    else format('(%s,%s)', p_lon, p_lat)
  end;
  begin
    execute format(
      'insert into addresses (user_id, label, line, phone, location, is_default, '
      '  floor, apartment, landmark, note) '
      'values (%L, %L, %L, %L, %L, %L, %L, %L, %L, %L) returning id',
      v_uid, v_label, v_line, v_phone, v_loc, v_default,
      v_floor, v_apartment, v_landmark, v_note) into v_id;
  exception when unique_violation then
    -- the index refused a second default: the same code, so the app retries
    raise exception using errcode = 'P0001', message = 'add_address:default_conflict';
  end;

  return v_id;
end;
$$;

revoke execute on function add_address(
  text, text, double precision, double precision, text, boolean, text, text,
  text, text) from public;
grant execute on function add_address(
  text, text, double precision, double precision, text, boolean, text, text,
  text, text) to authenticated;

comment on function add_address(
  text, text, double precision, double precision, text, boolean, text, text,
  text, text) is
  'The customer''s own address writer: line and phone always, the point when the customer gave one (0175), plus the floor, flat, landmark and note a rider needs at the door. Requires a users row, never a complete profile: profile_status() is the only judge of completeness.';
