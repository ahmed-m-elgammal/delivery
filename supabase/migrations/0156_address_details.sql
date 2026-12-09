-- 0156: a delivery address can say the floor, the flat, the building beside
-- it, and what the rider needs at the door.
--
-- Ali's review of the rider card (Telegram 83862323, 9 Dec 2026), point 4: the
-- card showed "12 Street 9" and nothing else, and a failed delivery starts at a
-- door with no floor on it. The four parts a customer already knows are
-- exactly the four a rider is missing.
--
-- They live on the address as four nullable text columns, typed once at
-- checkout. Null is the normal case, not an error: every address saved before
-- this migration has none, and a customer who skips all four is still saved.
--
-- The order carries a copy (orders.address_floor and the three beside it) for
-- the reason orders.address_line is already a snapshot (0006, 0035:214):
-- delete_my_account (0075) empties the address row, and the rider's card must
-- still say where the order went. The copy is filled by a trigger on insert
-- rather than inside place_order, because place_order is 296 lines and a copy
-- of it here would be a second source of truth for the money path (AGENTS.md
-- rule 4 caps a migration at 350 lines). A before-insert trigger reads the
-- address the order names and writes the four columns from it.
--
-- The caps are 20 characters for a floor and a flat, 120 for a landmark and
-- 200 for the note: a floor is a number and a letter or two, a landmark is one
-- sentence, a note is two. They are checked in add_address (so the app gets a
-- code it can say in the customer's language) and on the table (so a client
-- writing its own row through PostgREST, the gap 0086 names, cannot store a
-- paragraph in a floor). NOT VALID, as in 0086: the check binds every new and
-- updated row without refusing this migration on rows that already exist.
--
-- add_address keeps its first six parameters in the same order and gains four
-- optional ones, so every existing call site keeps working. The six-argument
-- function is dropped rather than left beside the new one: PostgREST picks a
-- function by the parameter names it is given, and two candidates for one call
-- is an ambiguity error at the client, not a fallback. Test 030's privilege
-- lines name the new signature for the same reason.

alter table addresses
  add column if not exists floor text,
  add column if not exists apartment text,
  add column if not exists landmark text,
  add column if not exists note text;

alter table addresses
  add constraint addresses_details_are_short check (
    (floor is null or length(btrim(floor)) between 1 and 20)
    and (apartment is null or length(btrim(apartment)) between 1 and 20)
    and (landmark is null or length(btrim(landmark)) between 1 and 120)
    and (note is null or length(btrim(note)) between 1 and 200)
  ) not valid;

alter table orders
  add column if not exists address_floor text,
  add column if not exists address_apartment text,
  add column if not exists address_landmark text,
  add column if not exists address_note text;

-- The snapshot. A pickup order has no address_id and keeps four nulls; an
-- order whose address was deleted after it was placed keeps what it copied
-- then, which is the point of a snapshot.
create or replace function orders_snapshot_address_details() returns trigger
language plpgsql as $f$
declare
  v_floor text;
  v_apartment text;
  v_landmark text;
  v_note text;
begin
  if new.address_id is null then
    return new;
  end if;
  select a.floor, a.apartment, a.landmark, a.note
    into v_floor, v_apartment, v_landmark, v_note
    from addresses a
   where a.id = new.address_id;
  new.address_floor := v_floor;
  new.address_apartment := v_apartment;
  new.address_landmark := v_landmark;
  new.address_note := v_note;
  return new;
end $f$;

drop trigger if exists orders_address_details on orders;
create trigger orders_address_details before insert on orders
  for each row execute function orders_snapshot_address_details();

-- the old signature, so one name never has two candidates
drop function if exists add_address(
  text, text, double precision, double precision, text, boolean);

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
  -- a real coordinate, and not the (0, 0) a device reports with no fix yet
  if p_lat is null or p_lon is null
     or p_lat < -90 or p_lat > 90 or p_lon < -180 or p_lon > 180
     or (p_lat = 0 and p_lon = 0) then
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
  -- a plain point type.
  v_loc := case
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
  'The customer''s own address writer: line, phone and point, plus the floor, flat, landmark and note a rider needs at the door. Requires a users row, never a complete profile: profile_status() is the only judge of completeness.';
