-- 0178: a customer asks to become a rider, from inside the app, and Ali decides.
--
-- What was missing: the only way into a rider role was admin_create_rider
-- (0059:83-99), which needs the person's email and a users row that already
-- exists, so Ali had to be told the email by hand. The spec has anyone asking
-- and Ali approving in the dashboard (spec-v3.1:33 and :68), and nothing in the
-- app or the server could write the row a request is: user_roles has a
-- read-only self policy (0017:79, 0023:58-59), no insert policy, and no
-- function. The admin riders screen has shown a 'requested' filter since 0059
-- with nothing able to fill it.
--
-- request_rider_role()
--   * writes the caller's own row only. There is no argument naming a user, so
--     one account cannot ask for another.
--   * writes 'requested' and nothing else. It never sets decided_by or
--     decided_at, never touches riders, and never writes 'approved': Ali's
--     decision stays the gate (admin_decide_rider, 0059:101-121), and a request
--     that could approve itself would be the hole this closes.
--   * refuses an account with no phone number ('rider:no_phone'). Ali decides
--     from the name, the email and the phone (D1): a request he cannot ring is
--     one the person waits on forever, so the row is not written until there is
--     a number to call.
--   * asking twice is the same as asking once: a row already 'requested'
--     answers 'requested' and keeps its requested_at, so a customer tapping the
--     button again does not push themselves to the back of the queue.
--   * an approved rider is refused. Driver mode is switched off by Ali through
--     admin_decide_rider (revoke), not by the rider dropping their own role: an
--     approved rider who could write 'requested' over 'approved' would take
--     themselves off the board mid-shift with the cash ledger still open.
--   * 'rejected' and 'revoked' may ask again, and the new request clears the
--     old decision (decided_by, decided_at) and takes a fresh requested_at. The
--     spec is silent on both, and this is the pick (D2): the queue is Ali's, so
--     asking again costs him one tap to refuse, while a permanent no would need
--     an appeal route the app does not have. A person refused for having no
--     licence can ask again after getting one, and a rider whose mode was
--     turned off can ask to come back.
--
-- cancel_rider_request()
--   * the way out of a request the person no longer wants, so the queue never
--     holds a request nobody is waiting on any more;
--   * deletes the caller's own row and only while it is 'requested'. An
--     approved row is left exactly as it is ('rider:no_request'): taking driver
--     mode away stays Ali's call, through admin_decide_rider;
--   * a 'rejected' or 'revoked' row is not a pending request either, and is
--     left alone for the same reason.
--
-- Errors are P0001 with 'rider:<code>', the shape 0090 uses: not_signed_in,
-- no_phone, already_a_rider, no_request.
--
-- The app reads its own row back through user_roles_read (0017:79) and its own
-- phone through users_self (0017:76); the admin queue reads it through
-- admin_riders_list (0059:69-89), which already orders requested rows first.
-- Neither changes here.

-- The caller's phone, or null when there is none or the account is gone.
-- Internal: no client grant.
create or replace function rider_request_phone(p_uid uuid) returns text
language sql stable security definer set search_path = public, pg_temp as $$
  select nullif(btrim(coalesce(u.phone, '')), '')
    from users u
   where u.id = p_uid and u.deleted_at is null
$$;

create or replace function request_rider_role() returns text
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := auth.uid();
  v_status text;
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

  -- one row per account. This lock only helps when the row is already there:
  -- with no row yet there is nothing to lock, so two taps at once can both fall
  -- through to the insert. That race is settled by the on conflict do update
  -- below, which rewrites the one row instead of adding a second.
  --
  -- The two paths then differ in one way worth knowing. The conflict path takes
  -- requested_at = now(), so a racing second tap moves the request to the front
  -- of the queue; the early return for a row already 'requested' leaves
  -- requested_at alone, so a settled second tap keeps its place. Both are the
  -- same person asking again within one gesture, so the difference is the gap
  -- between two taps and nothing more.
  select ur.status into v_status
    from user_roles ur
   where ur.user_id = v_uid and ur.role = 'rider'
     for update;

  if v_status = 'approved' then
    raise exception using errcode = 'P0001', message = 'rider:already_a_rider';
  end if;
  if v_status = 'requested' then
    return 'requested';
  end if;

  insert into user_roles (user_id, role, status, requested_at, decided_by, decided_at)
  values (v_uid, 'rider', 'requested', now(), null, null)
  on conflict (user_id, role) do update
     set status = 'requested',
         requested_at = now(),
         decided_by = null,
         decided_at = null;
  return 'requested';
end $$;

create or replace function cancel_rider_request() returns text
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception using errcode = 'P0001', message = 'rider:not_signed_in';
  end if;
  delete from user_roles
   where user_id = v_uid and role = 'rider' and status = 'requested';
  if not found then
    raise exception using errcode = 'P0001', message = 'rider:no_request';
  end if;
  return 'none';
end $$;

-- a guest cannot ask or cancel, a signed-in account can; the functions refuse
-- everyone else on their own, this only keeps the door shut at the grant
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
  foreach f in array array['request_rider_role()', 'cancel_rider_request()'] loop
    execute format('revoke all on function %s from public', f);
    if exists (select 1 from pg_roles where rolname = 'authenticated') then
      execute format('grant execute on function %s to authenticated', f);
    end if;
    if exists (select 1 from pg_roles where rolname = 'anon') then
      execute format('revoke all on function %s from anon', f);
    end if;
  end loop;
end $$;
