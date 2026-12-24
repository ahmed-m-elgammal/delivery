-- What a managed Supabase project has before the first migration runs, and a
-- plain Postgres 16 does not: the API roles, PostGIS, and pgcrypto.
--
-- Applied by tools/run_db_tests.sh when it starts its own database
-- (tools/db_local.mjs). On a real project every statement here is a no-op or
-- already true; CI's PostGIS containers never load this file.
--
-- Why a shim at all: the schema touches a very small slice of PostGIS - one
-- column type, four function calls, one index - and none of that needs a
-- geometry engine. The shim gives those calls their real answers, so a
-- migration that uses them is exercised here rather than skipped.

-- ===== the API roles =====
-- A managed project has them; a bare Postgres does not. 0033 grants to anon,
-- authenticated and service_role without a guard, so they have to exist before
-- it runs. tools/sql/db_scratch_stub.sql already makes authenticated.
do $shim$
begin
  if not exists (select 1 from pg_roles where rolname = 'anon') then
    create role anon nologin;
  end if;
  if not exists (select 1 from pg_roles where rolname = 'authenticated') then
    create role authenticated nologin;
  end if;
  if not exists (select 1 from pg_roles where rolname = 'service_role') then
    create role service_role nologin;
  end if;
  if not exists (select 1 from pg_roles where rolname = 'supabase_auth_admin') then
    create role supabase_auth_admin nologin;
  end if;
end $shim$;

-- ===== geography and geometry =====
-- Both are domains over point. A base type (what PostGIS has) cannot be built
-- from SQL alone: a base type needs C input/output functions. A domain is
-- enough for everything this schema does with the type - a column, a cast to
-- ::geometry, a gist index, and the functions below.
--
-- x is longitude and y is latitude, as in PostGIS, so st_x/st_y and the
-- lat/lon the admin cards read are the same numbers here as in production.
create domain geography as point;
create domain geometry as point;

-- SRID=4326;POINT(lon lat) -> point(lon, lat). The only WKT the schema writes.
create or replace function st_geogfromtext(p_wkt text) returns geography
language plpgsql immutable as $$
declare
  v_body text;
  v_x    double precision;
  v_y    double precision;
begin
  v_body := regexp_replace(p_wkt, '^SRID=[0-9]+;', '');
  if v_body !~* '^\s*POINT\s*\(' then
    raise exception 'db_local_shim: only POINT is supported, got %', p_wkt;
  end if;
  v_body := replace(replace(substring(v_body from '\((.*)\)'), ',', ' '), '  ', ' ');
  v_x := split_part(btrim(v_body), ' ', 1);
  v_y := split_part(btrim(v_body), ' ', 2);
  return point(v_x, v_y)::geography;
end;
$$;

-- st_makepoint(lon, lat) and st_setsrid carry no projection information at
-- 4326, which is the only SRID this schema uses.
create or replace function st_makepoint(p_x double precision, p_y double precision)
returns geometry language sql immutable as $$ select point(p_x, p_y)::geometry $$;

create or replace function st_setsrid(p geometry, p_srid integer)
returns geometry language sql immutable as $$ select p $$;

create or replace function st_setsrid(p geography, p_srid integer)
returns geography language sql immutable as $$ select p $$;

create or replace function st_srid(p geometry) returns integer
language sql immutable as $$ select 4326 $$;

create or replace function st_x(p point) returns double precision
language sql immutable as $$ select p[0]::double precision $$;

create or replace function st_y(p point) returns double precision
language sql immutable as $$ select p[1]::double precision $$;

-- st_distance in metres on the WGS84 spheroid, which is what PostGIS returns
-- for geography: Vincenty's inverse formula. The fee engine divides this by
-- 1000 for kilometres, so a metre of error is a piaster of error.
create or replace function st_distance(p_a point, p_b point) returns double precision
language plpgsql immutable as $$
declare
  a  constant double precision := 6378137.0;
  f  constant double precision := 1 / 298.257223563;
  b  constant double precision := a * (1 - f);
  -- radians
  l1 double precision := radians(p_a[1]);
  l2 double precision := radians(p_b[1]);
  dl double precision := radians(p_b[1] - p_a[1]);
  dn double precision := radians(p_b[0] - p_a[0]);
  u1 double precision;
  u2 double precision;
  sin_u1 double precision;
  cos_u1 double precision;
  sin_u2 double precision;
  cos_u2 double precision;
  lambda double precision;
  lambda_prev double precision;
  sin_sigma double precision;
  cos_sigma double precision;
  sigma double precision;
  sin_alpha double precision;
  cos2_alpha double precision;
  cos_2sm double precision;
  c double precision;
  i integer := 0;
  u_sq double precision;
  big_a double precision;
  big_b double precision;
begin
  -- point has no equality operator, so the coordinates are compared
  if p_a[0] = p_b[0] and p_a[1] = p_b[1] then
    return 0;
  end if;
  u1 := atan((1 - f) * tan(l1));
  u2 := atan((1 - f) * tan(l2));
  sin_u1 := sin(u1); cos_u1 := cos(u1);
  sin_u2 := sin(u2); cos_u2 := cos(u2);
  lambda := dn;
  loop
    i := i + 1;
    lambda_prev := lambda;
    sin_sigma := sqrt(power(cos_u2 * sin(lambda), 2)
                    + power(cos_u1 * sin_u2 - sin_u1 * cos_u2 * cos(lambda), 2));
    if sin_sigma = 0 then
      return 0;  -- coincident points
    end if;
    cos_sigma := sin_u1 * sin_u2 + cos_u1 * cos_u2 * cos(lambda);
    sigma := atan2(sin_sigma, cos_sigma);
    sin_alpha := cos_u1 * cos_u2 * sin(lambda) / sin_sigma;
    cos2_alpha := 1 - power(sin_alpha, 2);
    cos_2sm := case when cos2_alpha = 0 then 0
                    else cos_sigma - 2 * sin_u1 * sin_u2 / cos2_alpha end;
    c := f / 16 * cos2_alpha * (4 + f * (4 - 3 * cos2_alpha));
    lambda := dn + (1 - c) * f * sin_alpha
              * (sigma + c * sin_sigma
                 * (cos_2sm + c * cos_sigma * (-1 + 2 * power(cos_2sm, 2))));
    exit when abs(lambda - lambda_prev) < 1e-12 or i > 200;
  end loop;
  u_sq := cos2_alpha * (power(a, 2) - power(b, 2)) / power(b, 2);
  big_a := 1 + u_sq / 16384 * (4096 + u_sq * (-768 + u_sq * (320 - 175 * u_sq)));
  big_b := u_sq / 1024 * (256 + u_sq * (-128 + u_sq * (74 - 47 * u_sq)));
  return b * big_a * (sigma - big_b * sin_sigma
           * (cos_2sm + big_b / 4
              * (cos_sigma * (-1 + 2 * power(cos_2sm, 2))
                 - big_b / 6 * cos_2sm * (-3 + 4 * power(sin_sigma, 2))
                   * (-3 + 4 * power(cos_2sm, 2)))));
end;
$$;

create or replace function st_distance(p_a geography, p_b geography) returns double precision
language sql immutable as $$ select st_distance(p_a::point, p_b::point) $$;

create or replace function st_dwithin(p_a geography, p_b geography, p_metres double precision)
returns boolean language sql immutable as $$
  select st_distance(p_a::point, p_b::point) <= p_metres
$$;

-- ===== postgis, on the record =====
-- The schema and the tests both ask `pg_extension` whether PostGIS is there
-- before they use it (0037, 0086, 030, 175, 039). The shim answers the calls
-- PostGIS would answer, so the honest state to report is "installed": the
-- tests then exercise the same branch the managed project takes, instead of a
-- no-PostGIS branch that asserts the opposite of what the shim does.
insert into pg_extension (oid, extname, extowner, extnamespace, extrelocatable, extversion)
select 90001, 'postgis', (select oid from pg_roles where rolname = current_user),
       (select oid from pg_namespace where nspname = 'public'), false, '3.4.0'
 where not exists (select 1 from pg_extension where extname = 'postgis');

-- ===== temp tables under a switched role =====
-- Test files do `set role authenticated;` and then `create temp table`. Two
-- things a managed project gives that this engine does not:
--   * the TEMP privilege on the database, which is what lets a role have a
--     temp schema at all. The engine runs its session in template1, so it is
--     granted on every connectable database rather than on one name.
--   * a temp schema per role: here there is one per session, owned by the
--     session user, so the API roles are let into it as well.
-- Without both, every such file stops on "permission denied to create
-- temporary tables" or "permission denied for schema pg_temp_N".
do $temp$
declare
  d record;
  v_temp text;
begin
  for d in select datname from pg_database where datallowconn loop
    execute format('grant temp on database %I to anon, authenticated, service_role', d.datname);
  end loop;
  -- the warm-up table exists only to make the session's temp schema, so it can
  -- be named and granted
  create temp table db_local_temp_warmup (x int);
  drop table db_local_temp_warmup;
  select nspname into v_temp from pg_namespace where oid = pg_my_temp_schema();
  execute format('grant usage, create on schema %I to anon, authenticated, service_role', v_temp);
end $temp$;
