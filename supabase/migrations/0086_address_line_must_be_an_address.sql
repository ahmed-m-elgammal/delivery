-- 0086: an address line has to look like an address.
--
-- A saved row with line = '25-' was created at checkout and an order went out
-- on it. Nothing in the flow asked the line to contain a word: add_address
-- checked only "not empty, at most 200", and the table checked nothing at all.
--
-- The table is the layer that matters. The addresses policy (0017, re-created
-- in 0023) is `for all` with a USING clause on the owner, which is also the
-- WITH CHECK for inserts, so an authenticated customer can write their own
-- address rows through PostgREST without ever calling add_address. A guard
-- inside the function alone is a client-path guard.
--
-- The rule: at most 200 characters, at least one letter once trimmed. That
-- refuses '25-', '12345' and '-----', and accepts 'ش 9', 'بيت 4' and
-- 'Villa 7'. A length rule is not a substitute: long enough to refuse '25-'
-- it starts refusing short real addresses, and it still accepts '123456'.
--
-- The letter test is written as a strip, not as `~ '[[:alpha:]]'`, because
-- [[:alpha:]] follows the database's LC_CTYPE: under C or POSIX it matches
-- ASCII letters only, so 'ش' ~ '[[:alpha:]]' is false and the rule would
-- refuse every Arabic address while passing every English one, which would
-- look exactly like the rule working. The strip cannot do that: a letter of
-- any script survives it, and the sets that must not count are named
-- explicitly rather than left to the locale. Arabic-Indic and Eastern
-- Arabic-Indic digits are listed by hand because [[:digit:]] is ASCII 0-9 in
-- every locale, so '٢٥' would otherwise survive the strip and pass.
--
-- What it does not catch: a line made only of symbols ('★★★') is not a letter
-- and not stripped either, so it passes the table check. The app's own rule
-- (packages/cart, address_line.dart) is stricter and refuses it, and the two
-- are allowed to differ in that direction only: the client may keep the save
-- button off for a line the server would take, never the other way round.
--
-- A null line stays legal, on purpose: delete_my_account (0075) erases the
-- line by setting it to null on the way out, and a constraint that refused
-- null would make every account deletion fail. The write path is guarded
-- twice over: add_address refuses a null or blank line, and nothing else in
-- the app inserts an address row. A client writing its own row through
-- PostgREST can still create one with a null line: that is the one gap the
-- owner policy leaves, and null is exactly what deletion needs.
--
-- NOT VALID: the constraint binds every new and updated row without refusing
-- this migration on rows that already exist. Existing offenders are found
-- with:
--   select count(*) from addresses
--    where line is not null
--      and (btrim(line) = '' or length(btrim(line)) > 200
--           or regexp_replace(btrim(line),
--                '[[:digit:][:punct:][:space:]٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹،؛؟٪٫٬۔«»]',
--                '', 'g') = '');

alter table addresses
  add constraint addresses_line_is_an_address
  check (
    line is null
    or (
      length(btrim(line)) between 1 and 200
      -- a letter of any script survives the strip; digits of every set an
      -- Arabic address could hold, punctuation and spaces do not
      and regexp_replace(btrim(line),
            '[[:digit:][:punct:][:space:]٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹،؛؟٪٫٬۔«»]',
            '', 'g') <> ''
    )
  ) not valid;

-- the function, with the same rule and the code the app already maps to its
-- own localized line
create or replace function add_address(
  p_line text,
  p_phone text,
  p_lat double precision,
  p_lon double precision,
  p_label text default null,
  p_make_default boolean default true
) returns uuid
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := auth.uid();
  v_line text := btrim(coalesce(p_line, ''));
  v_phone text := btrim(coalesce(p_phone, ''));
  v_label text := nullif(btrim(coalesce(p_label, '')), '');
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
      'insert into addresses (user_id, label, line, phone, location, is_default) '
      'values (%L, %L, %L, %L, %L, %L) returning id',
      v_uid, v_label, v_line, v_phone, v_loc, v_default) into v_id;
  exception when unique_violation then
    -- the index refused a second default: the same code, so the app retries
    raise exception using errcode = 'P0001', message = 'add_address:default_conflict';
  end;

  return v_id;
end;
$$;

revoke execute on function add_address(text, text, double precision, double precision, text, boolean) from public;
grant execute on function add_address(text, text, double precision, double precision, text, boolean) to authenticated;
