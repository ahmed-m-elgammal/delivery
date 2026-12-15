-- 0181: the decision half of the rider request, as the review and the policy
-- call of 15 Dec 2026 settled it (set by main under Ali's delegation). 0178 (this branch, unmerged) wrote the request and left the
-- admin's decide function as 0059 had it; this migration replaces all four
-- functions with the versions the dashboard and the app are built against.
--
-- It is a new number rather than an edit of 0178 because a migration that has
-- run anywhere is never re-applied (tools/check_migration_immutability.sh), so
-- the change has to arrive as its own file. Where a rule below contradicts
-- 0178's header comment, this file is the rule: 0178's text described the
-- behaviour before the policy call of 15 Dec 2026 (main, under Ali's
-- delegation, correctable).
--
-- request_rider_role()
--   * writes the caller's own row only. There is no argument naming a user, so
--     one account cannot ask for another.
--   * writes 'requested' and nothing else. It never sets decided_by or
--     decided_at, never touches riders, and never writes 'approved': Ali's
--     decision stays the gate, and a request that could approve itself would be
--     the hole this closes.
--   * refuses an account with no number to ring ('rider:no_phone'). Ali decides
--     from the name, the email and the phone, so a request he cannot ring is
--     one the person waits on forever. The number is counted in digits after
--     the usual separators are dropped, and 7 to 15 of them are required: a
--     half-typed number is not a number to ring.
--   * asking twice is the same as asking once. A row already 'requested' is a
--     true no-op: the early return leaves requested_at alone, and the conflict
--     path below does not touch a pending row either, so a repeat tap never
--     moves the request to the back of the queue.
--   * an approved rider is refused. Driver mode is switched off by Ali through
--     admin_decide_rider, not by the rider dropping their own role: an approved
--     rider who could write 'requested' over 'approved' would take themselves
--     off the board mid-shift with the cash ledger still open.
--   * a rejected applicant may ask again, but not at once: the refusal stands
--     for rider_request_cooldown() (24 hours, one named constant below), and
--     inside that window the call answers 'rider:request_cooldown'. Set by
--     main under Ali's delegation on 15 Dec 2026, correctable: a refused
--     applicant may re-apply, with a short cooldown enforced here.
--   * a revoked rider may NOT ask on their own ('rider:not_eligible'). Their
--     screen says rider access is off and offers support, and bringing them
--     back is the admin's explicit restore in admin_decide_rider. The same
--     call, same day. So the conflict path is restricted to a 'rejected' row
--     that is past its cooldown: nothing can be written over a row an admin
--     approved while the call was in flight, which an unconditional
--     on-conflict update could demote and clear.
--
-- cancel_rider_request()
--   * the way out of a request the person no longer wants, so the queue never
--     holds a request nobody is waiting on any more;
--   * deletes the caller's own row and only while it is 'requested'. An
--     approved row is left exactly as it is ('rider:no_request'): taking driver
--     mode away stays Ali's call, through admin_decide_rider.
--
-- admin_decide_rider(p_user, p_decision, p_expected_requested_at)
--   * replaces the 0059 version, whose approve/reject worked on any row by user
--     id. A queue decision now names the request it was taken on: the row must
--     still be 'requested' and still carry the requested_at the admin's screen
--     showed, checked in the same UPDATE that decides it, so a stale click
--     cannot approve an application that was cancelled or asked again since.
--     On a mismatch it answers 'admin_money:request_changed' and changes
--     nothing, and the dashboard reloads the queue.
--   * an explicit restore stays: approve with no version, on a rejected or
--     revoked row, is the admin deliberately bringing a rider back. It is the
--     only way back for a revoked rider.
--   * revoke needs an approved row ('admin_money:not_a_rider' otherwise), so a
--     pending request is refused or approved and never silently revoked.
--   * a null decision is refused. `p_decision not in (...)` is null for a null
--     argument, which passes an `if` built only on that test.
--
-- The history: every request, cancel and decision writes one audit_log row
-- (0011, append-only) with action 'rider_requested', 'rider_request_cancelled',
-- 'rider_approved', 'rider_rejected', 'rider_revoked' or 'rider_restored', the
-- actor, and the status it moved from and to. user_roles holds one row per
-- account, so cancelling and asking again would otherwise erase who decided
-- what and when; the audit log keeps it, and the admin audit feed (0146) shows
-- it.
--
-- Errors are P0001 with 'rider:<code>' for the app's own calls: not_signed_in,
-- no_phone, already_a_rider, request_cooldown, not_eligible, request_changed,
-- no_request. The admin side keeps 0059's 'admin_money:<code>': not_admin,
-- not_signed_in, invalid_decision, not_a_rider, request_changed.
--
-- Every function here is security definer with search_path pinned to public,
-- pg_temp. The app reads its own row back through user_roles_read (0017:79) and
-- its own phone through users_self (0017:76); the admin queue reads it through
-- admin_riders_list (0059:69-89), which already orders requested rows first and
-- carries requested_at for the version above.

-- How long a refusal stands before the same person may ask again. One constant,
-- so the number changes in one place.
create or replace function rider_request_cooldown() returns interval
language sql immutable as $$ select interval '24 hours' $$;

-- The caller's phone as a number to ring, or null when there is none, the
-- account is gone, or what is stored is not a number (7 to 15 digits once the
-- separators are dropped). Internal: no client grant.
create or replace function rider_request_phone(p_uid uuid) returns text
language sql stable security definer set search_path = public, pg_temp as $$
  select case
           when length(digits) between 7 and 15 then digits
           else null
         end
    from (
      select regexp_replace(coalesce(u.phone, ''), '[^0-9]', '', 'g') as digits
        from users u
       where u.id = p_uid and u.deleted_at is null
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
  -- row itself.
  insert into user_roles (user_id, role, status, requested_at, decided_by, decided_at)
  values (v_uid, 'rider', 'requested', now(), null, null)
  on conflict (user_id, role) do update
     set status = 'requested',
         requested_at = now(),
         decided_by = null,
         decided_at = null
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

create or replace function cancel_rider_request() returns text
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := auth.uid();
  v_requested timestamptz;
begin
  if v_uid is null then
    raise exception using errcode = 'P0001', message = 'rider:not_signed_in';
  end if;
  delete from user_roles
   where user_id = v_uid and role = 'rider' and status = 'requested'
  returning requested_at into v_requested;
  if not found then
    raise exception using errcode = 'P0001', message = 'rider:no_request';
  end if;
  insert into audit_log (actor_id, action, table_name, row_id, diff)
  values (v_uid, 'rider_request_cancelled', 'user_roles', v_uid::text,
          jsonb_build_object('status_from', 'requested', 'requested_at', v_requested));
  return 'none';
end $$;

-- The 2-argument version must go: it is the one that approves any row by user
-- id, and leaving it beside the new one would leave both callable.
drop function if exists admin_decide_rider(uuid, text);

create or replace function admin_decide_rider(
  p_user uuid,
  p_decision text,
  p_expected_requested_at timestamptz default null
) returns void
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_requested timestamptz;
begin
  perform money_require_admin();
  if p_decision is null or p_decision not in ('approve', 'reject', 'revoke') then
    perform money_fail('invalid_decision');
  end if;

  if p_decision = 'revoke' then
    -- driver mode off: only a rider who has it can lose it
    update user_roles
       set status = 'revoked', decided_by = auth.uid(), decided_at = now()
     where user_id = p_user and role = 'rider' and status = 'approved'
    returning requested_at into v_requested;
    if not found then perform money_fail('not_a_rider'); end if;
    -- driver mode goes off at once: no shift, not online
    update riders set is_online = false, current_shift_id = null where user_id = p_user;
    update shifts set ended_at = now() where rider_id = p_user and ended_at is null;
    insert into audit_log (actor_id, action, table_name, row_id, diff)
    values (auth.uid(), 'rider_revoked', 'user_roles', p_user::text,
            jsonb_build_object('status_from', 'approved', 'status_to', 'revoked'));
    return;
  end if;

  -- A queue decision names the application it was taken on: the row must still
  -- be pending and still carry that requested_at, checked in the same UPDATE
  -- that decides it. No version means the admin is acting on a decided row,
  -- which is a restore and not a queue decision.
  if p_expected_requested_at is not null then
    update user_roles
       set status = case p_decision when 'approve' then 'approved' else 'rejected' end,
           decided_by = auth.uid(), decided_at = now()
     where user_id = p_user
       and role = 'rider'
       and status = 'requested'
       and requested_at = p_expected_requested_at
    returning requested_at into v_requested;
    if not found then perform money_fail('request_changed'); end if;
    insert into audit_log (actor_id, action, table_name, row_id, diff)
    values (auth.uid(),
            case p_decision when 'approve' then 'rider_approved' else 'rider_rejected' end,
            'user_roles', p_user::text,
            jsonb_build_object('status_from', 'requested',
                               'status_to', case p_decision when 'approve' then 'approved' else 'rejected' end,
                               'requested_at', v_requested));
  else
    -- rejecting with no application named would reject whatever is pending
    if p_decision = 'reject' then perform money_fail('invalid_decision'); end if;
    update user_roles
       set status = 'approved', decided_by = auth.uid(), decided_at = now()
     where user_id = p_user and role = 'rider' and status in ('rejected', 'revoked');
    if not found then perform money_fail('request_changed'); end if;
    insert into audit_log (actor_id, action, table_name, row_id, diff)
    values (auth.uid(), 'rider_restored', 'user_roles', p_user::text,
            jsonb_build_object('status_to', 'approved'));
  end if;

  if p_decision = 'approve' then
    insert into riders (user_id) values (p_user) on conflict do nothing;
  end if;
end $$;

-- a guest cannot ask or cancel, a signed-in account can; the admin entry point
-- keeps the grant 0059 gave it. The functions refuse everyone else themselves,
-- this only keeps the door shut at the grant.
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
  foreach f in array array['admin_decide_rider(uuid, text, timestamptz)'] loop
    execute format('revoke all on function %s from public', f);
    if exists (select 1 from pg_roles where rolname = 'authenticated') then
      execute format('grant execute on function %s to authenticated', f);
    end if;
    if exists (select 1 from pg_roles where rolname = 'anon') then
      execute format('revoke all on function %s from anon', f);
    end if;
  end loop;
end $$;
