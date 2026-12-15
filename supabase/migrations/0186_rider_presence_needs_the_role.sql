-- 0186: presence cannot outlive the role, and the shift lock the shifts branch
-- added to admin_decide_rider survives this branch's decision rewrite.
--
-- set_rider_online (0090:70-82) checked the role before it wrote but took no
-- lock, so an Online tap already in flight could commit after a revoke or a
-- deletion cleared the flag and leave a rider who is no longer allowed to ride
-- sitting online. It now takes the applicant's users row first, with FOR NO KEY
-- UPDATE, in the same order every other rider writer uses, and rechecks under
-- that lock that the account is live and the role approved.
--
-- The shifts branch (641, 0180) redefines this function: its body needs an open
-- shift before a rider can be online, and it takes an advisory lock on
-- 'rider_shift:<user>'. 0180 lands before this file, so this body is 0180's with
-- the users lock added, and it asks for the open shift only when that helper
-- exists, so this branch works with or without 641 merged. The advisory lock is
-- kept, and taken AFTER the users row, which is the one order: a start, an end
-- and this toggle take the advisory lock and no users lock, so nothing waits on
-- users while holding it.
--
-- admin_decide_rider is redefined here for the same reason: 0180 adds the
-- advisory lock to the revoke so a revoke cannot land between a shift start's
-- insert and its flag write, and this branch's revision-bound decision (0185)
-- would otherwise be the later definition and silently drop it.
--
-- riders.is_online is the figure the dispatch board's riders_available counts
-- (0177), so the flag itself is now only ever true for an approved, live rider:
-- a trigger refuses to write it otherwise, whatever path does the writing
-- (0180's start shift included), and the rows that predate the rule are cleared
-- once. That keeps 0177's count honest without re-creating its body from an
-- unmerged branch.
--
-- Every function here is security definer with search_path pinned to public,
-- pg_temp.

create or replace function set_rider_online(p_online boolean) returns boolean
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := rider_uid();
  v_deleted timestamptz;
  v_status text;
  v_shift uuid;
begin
  -- the applicant's row first, the same order every rider writer uses
  select u.deleted_at into v_deleted from users u where u.id = v_uid for no key update;
  if not found then
    raise exception using errcode = 'P0001', message = 'rider:not_signed_in';
  end if;
  select ur.status into v_status
    from user_roles ur
   where ur.user_id = v_uid and ur.role = 'rider';
  if v_deleted is not null or v_status is distinct from 'approved' then
    raise exception using errcode = 'P0001', message = 'rider:not_a_rider';
  end if;

  perform pg_advisory_xact_lock(hashtextextended('rider_shift:' || v_uid::text, 0));
  if p_online then
    -- 0090's first refusal stays first: a user with no riders row is told that,
    -- not that he has no period to be online in
    if not exists (select 1 from riders where user_id = v_uid) then
      raise exception using errcode = 'P0001', message = 'rider:no_rider_row';
    end if;
    -- 0180's rule, asked for only when that migration is present: being online
    -- is being on a shift, so there has to be one open
    if to_regprocedure('public.rider_open_shift_id(uuid)') is not null then
      execute 'select rider_open_shift_id($1)' into v_shift using v_uid;
      if v_shift is null then
        raise exception using errcode = 'P0001', message = 'rider:no_open_shift';
      end if;
    end if;
  elsif rider_has_active_part(v_uid) then
    -- 0090's refusal, in 0090's order: an unfinished part is the reason he
    -- cannot stop, and it is checked before anything is written
    raise exception using errcode = 'P0001', message = 'rider:active_part';
  end if;

  update riders set is_online = p_online where user_id = v_uid;
  if not found then
    raise exception using errcode = 'P0001', message = 'rider:no_rider_row';
  end if;
  return p_online;
end $$;

-- this branch's decision (0185), with the shift lock 0180 added
create or replace function admin_decide_rider(
  p_user uuid,
  p_decision text,
  p_expected_revision uuid
) returns void
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_status text;
  v_generation uuid;
  v_revision uuid;
  v_requested timestamptz;
  v_deleted timestamptz;
  v_to text;
  v_new uuid;
begin
  perform money_require_admin();
  if p_decision is null or p_decision not in ('approve', 'reject', 'revoke', 'restore') then
    perform money_fail('invalid_decision');
  end if;
  if p_expected_revision is null then
    perform money_fail('request_changed');
  end if;

  select u.deleted_at into v_deleted from users u where u.id = p_user for no key update;
  if not found then
    perform money_fail('no_account');
  end if;

  select ur.status, ur.request_generation, ur.decision_revision, ur.requested_at
    into v_status, v_generation, v_revision, v_requested
    from user_roles ur
   where ur.user_id = p_user and ur.role = 'rider'
     for update;
  if v_status is null then
    perform money_fail('not_a_rider');
  end if;
  if v_revision is distinct from p_expected_revision then
    perform money_fail('request_changed');
  end if;

  if p_decision = 'revoke' then
    if v_status <> 'approved' then
      perform money_fail('not_a_rider');
    end if;
    -- the key a shift start, a shift end and the toggle take, so a revoke
    -- cannot land between a start's insert and its flag write (0180)
    perform pg_advisory_xact_lock(hashtextextended('rider_shift:' || p_user::text, 0));
    update user_roles
       set status = 'revoked', decided_by = auth.uid(), decided_at = now(),
           decision_revision = gen_random_uuid()
     where user_id = p_user and role = 'rider' and status = 'approved'
    returning decision_revision into v_new;
    update riders set is_online = false, current_shift_id = null where user_id = p_user;
    update shifts set ended_at = now() where rider_id = p_user and ended_at is null;
    insert into audit_log (actor_id, action, table_name, row_id, diff)
    values (auth.uid(), 'rider_revoked', 'user_roles', p_user::text,
            jsonb_build_object('status_from', 'approved', 'status_to', 'revoked',
                               'request_generation', v_generation,
                               'requested_at', v_requested,
                               'decision_revision', v_new));
    return;
  end if;

  if v_deleted is not null then
    perform money_fail('no_account');
  end if;

  if p_decision = 'restore' then
    if v_status not in ('rejected', 'revoked') then
      perform money_fail('request_changed');
    end if;
    update user_roles
       set status = 'approved', decided_by = auth.uid(), decided_at = now(),
           decision_revision = gen_random_uuid()
     where user_id = p_user and role = 'rider'
    returning decision_revision into v_new;
    insert into riders (user_id) values (p_user) on conflict do nothing;
    insert into audit_log (actor_id, action, table_name, row_id, diff)
    values (auth.uid(), 'rider_restored', 'user_roles', p_user::text,
            jsonb_build_object('status_from', v_status, 'status_to', 'approved',
                               'request_generation', v_generation,
                               'requested_at', v_requested,
                               'decision_revision', v_new));
    return;
  end if;

  if v_status <> 'requested' then
    perform money_fail('request_changed');
  end if;
  v_to := case p_decision when 'approve' then 'approved' else 'rejected' end;
  update user_roles
     set status = v_to, decided_by = auth.uid(), decided_at = now(),
         decision_revision = gen_random_uuid()
   where user_id = p_user and role = 'rider' and status = 'requested'
  returning decision_revision into v_new;
  if p_decision = 'approve' then
    insert into riders (user_id) values (p_user) on conflict do nothing;
  end if;
  insert into audit_log (actor_id, action, table_name, row_id, diff)
  values (auth.uid(),
          case p_decision when 'approve' then 'rider_approved' else 'rider_rejected' end,
          'user_roles', p_user::text,
          jsonb_build_object('status_from', 'requested', 'status_to', v_to,
                             'request_generation', v_generation,
                             'requested_at', v_requested,
                             'decision_revision', v_new));
end $$;

-- is_online only ever true for a rider who may ride: the dispatch board's
-- riders_available counts this flag (0177), and every writer of it goes through
-- this trigger.
create or replace function riders_online_needs_an_approved_live_rider() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if new.is_online and not exists (
    select 1
      from user_roles ur
      join users u on u.id = ur.user_id
     where ur.user_id = new.user_id and ur.role = 'rider'
       and ur.status = 'approved' and u.deleted_at is null) then
    new.is_online := false;
    new.current_shift_id := null;
  end if;
  return new;
end $$;

drop trigger if exists riders_online_needs_an_approved_live_rider on riders;
create trigger riders_online_needs_an_approved_live_rider
  before insert or update of is_online on riders
  for each row execute function riders_online_needs_an_approved_live_rider();

-- the rows that predate the rule
update riders r
   set is_online = false, current_shift_id = null
 where r.is_online
   and not exists (
     select 1
       from user_roles ur
       join users u on u.id = ur.user_id
      where ur.user_id = r.user_id and ur.role = 'rider'
        and ur.status = 'approved' and u.deleted_at is null);
