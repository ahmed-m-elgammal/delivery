-- 0033: table privileges for the API roles.
--
-- Supabase creates anon, authenticated and service_role and grants them DML on
-- schema public. Our migrations create tables as postgres without those
-- defaults, so on marketak-test PostgREST answered
--   42501 permission denied for table vendor_types
-- before RLS ever ran: 42501 is a table privilege error, an RLS denial is a
-- 200 with an empty array. Row level security stays the gate; this only lets a
-- request reach it. Policies (0017 and later) still decide every row.
--
-- The local test harness creates and grants to authenticated, which is why the
-- suite never caught this; the migration now makes both environments agree.

do $$
declare
  role_name text;
begin
  foreach role_name in array array['anon', 'authenticated', 'service_role'] loop
    if not exists (select 1 from pg_roles where rolname = role_name) then
      execute format('create role %I nologin', role_name);
    end if;
  end loop;
end $$;

grant usage on schema public to anon, authenticated, service_role;

grant select, insert, update, delete on all tables in schema public
  to anon, authenticated, service_role;
grant usage, select on all sequences in schema public
  to anon, authenticated, service_role;

-- Functions are deliberately left alone: 0019 and 0021 revoked execute on the
-- server-only engines (calc_delivery_fee, price_promo, redeem_promo and the
-- ledger writers) from public, anon and authenticated, and a blanket grant
-- here would hand them straight back to clients. The helpers policies call
-- (has_role, is_admin, is_vendor_member) keep the default PUBLIC execute.

-- 0027 scoped the notification update grant to read_at; the blanket grant
-- above would widen it back to every column, so put the narrow grant back.
do $$
begin
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    revoke update on notifications from authenticated;
    grant update (read_at) on notifications to authenticated;
  end if;
end $$;

-- tables added by later migrations get the same treatment
alter default privileges in schema public
  grant select, insert, update, delete on tables to anon, authenticated, service_role;
alter default privileges in schema public
  grant usage, select on sequences to anon, authenticated, service_role;

-- 0002's users_self_update policy lets a customer write any column of their own
-- row. With a blanket table grant that would include deleted_at, is_blocked,
-- is_flagged, refusal_count and profile_complete, which are server decisions.
-- Account deletion is a planned screen (tasks 1.19), but rules-v1 6 (Q41,
-- closed, Ali 51996583) says a rider with unsettled cash cannot delete until it
-- is settled, so deleted_at has to go through a server function, never a raw
-- client update. Customers keep the profile columns.
do $$
begin
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    revoke update on users from authenticated;
    grant update (display_name, phone, locale) on users to authenticated;
  end if;
end $$;
