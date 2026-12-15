-- 0182: the request side of a driver-mode request, reviewed. 0181 (this branch)
-- wrote the request first; this file supersedes its functions rather than
-- editing it, because 0181 has already run on the CI database and on
-- marketak-test and a recorded migration is never re-applied
-- (tools/check_migration_immutability.sh). Everything here is idempotent, so a
-- database that never saw 0181 ends in the same place as one that did.
--
-- Why the row needs a token at all. requested_at was the version the dashboard
-- sent back with a decision, and it is not unique: now() is the transaction
-- start, so two requests submitted in one transaction carry the same stamp, and
-- a display timestamp is a poor identity for "the application the admin had on
-- screen". user_roles.request_generation is that identity instead: an opaque
-- uuid, new on every request, so a decision or a cancel names exactly one
-- application and nothing else can match it.
--
-- request_rider_role()
--   * writes the caller's own row only, and writes 'requested' and nothing
--     else: it never sets decided_by or decided_at, never touches riders, and
--     never writes 'approved'. Ali's decision stays the gate.
--   * refuses an account with no number to ring ('rider:no_phone'). The number
--     is checked, not just cleaned: anything but digits, spaces, +, -, brackets
--     and dots is refused, a raw value longer than 24 characters is refused,
--     and 7 to 15 digits are required once the separators are dropped.
--   * asking twice is a no-op that keeps requested_at and the generation.
--   * an approved rider is refused ('rider:already_a_rider'); a revoked one may
--     not ask at all ('rider:not_eligible'), because only the admin's explicit
--     restore (0183) brings them back.
--   * a rejected applicant may ask again after rider_request_cooldown()
--     ('rider:request_cooldown'), and the conflict path that settles an insert
--     race is restricted to exactly that row, so it can never overwrite an
--     approval made while the call was in flight.
--
-- cancel_rider_request(p_expected_generation)
--   * names the application it cancels: a phone still showing the screen from
--     before a cancel-and-re-ask cannot withdraw the newer request
--     ('rider:request_changed');
--   * deletes the caller's own row and only while it is 'requested'. An
--     approved row is left as it is ('rider:no_request').
--
-- Errors are P0001 with 'rider:<code>': not_signed_in, no_phone,
-- already_a_rider, request_cooldown, not_eligible, request_changed, no_request.
-- Every function here is security definer with search_path pinned to public,
-- pg_temp.

-- The identity of one application. A uuid rather than a timestamp: two requests
-- submitted in one transaction share now(), and a decision has to name exactly
-- one of them.
alter table user_roles
  add column if not exists request_generation uuid not null default gen_random_uuid();

-- How long a refusal stands before the same person may ask again. One constant,
-- so the number changes in one place.
create or replace function rider_request_cooldown() returns interval
language sql immutable as $$ select interval '24 hours' $$;

-- The caller's phone as a number to ring, or null when there is none, the
-- account is gone, or what is stored is not a phone number: anything but digits
-- and the separators people type is refused rather than stripped, a raw value
-- over 24 characters is refused, and 7 to 15 digits are required. Internal: no
-- client grant.
create or replace function rider_request_phone(p_uid uuid) returns text
language sql stable security definer set search_path = public, pg_temp as $$
  select case
           when raw = '' then null
           when raw ~ '[^0-9 +().-]' then null
           when length(raw) > 24 then null
           when length(digits) between 7 and 15 then digits
           else null
         end
    from (
      select raw, regexp_replace(raw, '[^0-9]', '', 'g') as digits
        from (
          select btrim(coalesce(u.phone, '')) as raw
            from users u
           where u.id = p_uid and u.deleted_at is null
        ) r
    ) d
$$;

create or replace function request_rider_role() returns text
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := auth.uid();
  v_status text;
  v_decided timestamptz;
  v_after text;
begin
  if v_uid is null then
    raise exception using errcode = 'P0001', message = 'rider:not_signed_in';
  end if;
  if not exists (select 1 from users u where u.id = v_uid and u.deleted_at is null) then
    raise exception using errcode = 'P0001', message = 'rider:not_signed_in';
  end if;
  if rider_request_phone(v_uid) is null then
    raise exception using errcode = 'P0001', message = 'rider:no_phone';
  end if;

  -- One row per account. This lock only helps when the row is already there:
  -- with no row yet there is nothing to lock, so two taps at once can both fall
  -- through to the insert below.
  select ur.status, ur.decided_at into v_status, v_decided
    from user_roles ur
   where ur.user_id = v_uid and ur.role = 'rider'
     for update;

  if v_status = 'approved' then
    raise exception using errcode = 'P0001', message = 'rider:already_a_rider';
  end if;
  if v_status = 'revoked' then
    raise exception using errcode = 'P0001', message = 'rider:not_eligible';
  end if;
  if v_status = 'requested' then
    return 'requested';
  end if;
  if v_status = 'rejected' and v_decided is not null
     and v_decided > now() - rider_request_cooldown() then
    raise exception using errcode = 'P0001', message = 'rider:request_cooldown';
  end if;

  -- The insert, or the re-request of a refused row that is past its cooldown
  -- and only that: an approved, revoked or freshly refused row matches no
  -- branch, so nothing is written over it and the answer below comes from the
  -- row itself. Either way the new application gets its own generation.
  insert into user_roles (user_id, role, status, requested_at, decided_by, decided_at,
                          request_generation)
  values (v_uid, 'rider', 'requested', now(), null, null, gen_random_uuid())
  on conflict (user_id, role) do update
     set status = 'requested',
         requested_at = now(),
         decided_by = null,
         decided_at = null,
         request_generation = gen_random_uuid()
   where user_roles.status = 'rejected'
     and (user_roles.decided_at is null
          or user_roles.decided_at <= now() - rider_request_cooldown())
  returning status into v_after;

  if v_after = 'requested' then
    insert into audit_log (actor_id, action, table_name, row_id, diff)
    values (v_uid, 'rider_requested', 'user_roles', v_uid::text,
            jsonb_build_object('status_to', 'requested', 'requested_at', now()));
    return 'requested';
  end if;

  select ur.status, ur.decided_at into v_status, v_decided
    from user_roles ur
   where ur.user_id = v_uid and ur.role = 'rider';
  if v_status = 'approved' then
    raise exception using errcode = 'P0001', message = 'rider:already_a_rider';
  end if;
  if v_status = 'requested' then
    return 'requested';
  end if;
  if v_status = 'revoked' then
    raise exception using errcode = 'P0001', message = 'rider:not_eligible';
  end if;
  if v_status = 'rejected' then
    raise exception using errcode = 'P0001', message = 'rider:request_cooldown';
  end if;
  raise exception using errcode = 'P0001', message = 'rider:request_changed';
end $$;

-- the 0-argument cancel cannot stay beside the versioned one
drop function if exists cancel_rider_request();

create or replace function cancel_rider_request(p_expected_generation uuid) returns text
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := auth.uid();
  v_generation uuid;
  v_requested timestamptz;
begin
  if v_uid is null then
    raise exception using errcode = 'P0001', message = 'rider:not_signed_in';
  end if;
  select ur.request_generation, ur.requested_at into v_generation, v_requested
    from user_roles ur
   where ur.user_id = v_uid and ur.role = 'rider' and ur.status = 'requested'
     for update;
  if not found then
    raise exception using errcode = 'P0001', message = 'rider:no_request';
  end if;
  -- a screen left open from before a cancel-and-re-ask names the older request
  if p_expected_generation is null or v_generation is distinct from p_expected_generation then
    raise exception using errcode = 'P0001', message = 'rider:request_changed';
  end if;
  delete from user_roles
   where user_id = v_uid and role = 'rider' and status = 'requested';
  insert into audit_log (actor_id, action, table_name, row_id, diff)
  values (v_uid, 'rider_request_cancelled', 'user_roles', v_uid::text,
          jsonb_build_object('status_from', 'requested', 'requested_at', v_requested));
  return 'none';
end $$;

-- a guest cannot ask or cancel, a signed-in account can; the admin entry point
-- (0182) keeps the grant 0059 gave it. The functions refuse everyone else
-- themselves, this only keeps the door shut at the grant.
do $$
declare f text;
begin
  foreach f in array array['rider_request_phone(uuid)'] loop
    execute format('revoke all on function %s from public', f);
    if exists (select 1 from pg_roles where rolname = 'authenticated') then
      execute format('revoke all on function %s from authenticated', f);
    end if;
    if exists (select 1 from pg_roles where rolname = 'anon') then
      execute format('revoke all on function %s from anon', f);
    end if;
  end loop;
  foreach f in array array['request_rider_role()', 'cancel_rider_request(uuid)'] loop
    execute format('revoke all on function %s from public', f);
    if exists (select 1 from pg_roles where rolname = 'authenticated') then
      execute format('grant execute on function %s to authenticated', f);
    end if;
    if exists (select 1 from pg_roles where rolname = 'anon') then
      execute format('revoke all on function %s from anon', f);
    end if;
  end loop;
end $$;
