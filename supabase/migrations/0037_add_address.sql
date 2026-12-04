-- 0037: add_address, the customer adds a delivery address.
--
-- The app cannot insert this row itself: addresses.location is
-- geography(Point,4326) NOT NULL, and the client has no business building a
-- point or choosing which address is the default. So one function owns both:
-- it builds the point from the coordinates the device reported, and it keeps
-- exactly one default address per customer, in the same transaction.
--
-- Coordinates are checked here, not trusted from the client: latitude and
-- longitude must be real coordinates and not the (0, 0) "null island" a device
-- reports before it has a fix.
--
-- Errors are P0001 with the message 'add_address:<code>' so the app maps the
-- code to a localized line, never to server text:
--   not_signed_in, profile_incomplete, invalid_line, invalid_phone,
--   invalid_location, label_too_long, too_many, default_conflict

-- One default per customer is a rule the database holds, not only the
-- transaction: two concurrent calls could each clear the old default and then
-- insert, which leaves a customer with two. The partial unique index makes the
-- second insert impossible; the function also locks the customer's row so the
-- calls run one after the other, and turns a conflict into a code the app can
-- explain.
--
-- Keep the newest default before the index can hold it (a database that
-- already has two would refuse the index).
with ranked as (
  select id, row_number() over (
    partition by user_id order by updated_at desc, created_at desc, id
  ) as rn
    from addresses
   where is_default and deleted_at is null
)
update addresses a
   set is_default = false
  from ranked r
 where a.id = r.id and r.rn > 1;

create unique index if not exists addresses_one_default
  on addresses (user_id)
  where is_default and deleted_at is null;

-- how many addresses a customer may save: a business value, so it is a
-- setting (AGENTS.md rule 5), read by the function on every call
insert into settings (key, value, description)
values ('max_saved_addresses', '10'::jsonb,
        'Most delivery addresses one customer can save')
on conflict (key) do nothing;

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

  -- the text guards are technical limits, not business rules
  if v_line = '' or length(v_line) > 200 then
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
